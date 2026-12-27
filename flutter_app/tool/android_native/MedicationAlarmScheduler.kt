package com.sehati.app

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.util.Calendar

/** Independent, device-local one-shot scheduler. It never reads or requires cloud data. */
object MedicationAlarmScheduler {
    private const val PREFS = "sehati_medication_alarm_plans"
    private const val CHANNEL = "sehati_medication_alarm_native_v1"
    private const val SEP = "|"
    private const val LEGACY_PREFS = "medication_local_reminders"
    private const val LEGACY_SEPARATOR = "\u001f"

    private fun preferences(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Imports schedules and dose history saved by the previous Kotlin app. */
    private fun migrateLegacyPlans(context: Context) {
        val legacy = context.getSharedPreferences(LEGACY_PREFS, Context.MODE_PRIVATE)
        val current = preferences(context)
        legacy.all.toMap().forEach { (id, raw) ->
            val values = (raw as? String)?.split(LEGACY_SEPARATOR) ?: return@forEach
            val legacyThreeFieldPlan = values.size == 3
            val activePlan = values.size >= 5 && values[4] == "1"
            if (!legacyThreeFieldPlan && !activePlan) {
                legacy.edit().remove(id).apply()
                return@forEach
            }
            val medicine = values[0]
            val dose = values[1]
            val rawTimes = if (legacyThreeFieldPlan) values[2] else values[3]
            val times = rawTimes.split(",").map { it.trim() }.filter {
                it.matches(Regex("^([01]\\d|2[0-3]):[0-5]\\d$"))
            }.distinct()
            val endDate = if (legacyThreeFieldPlan) "" else values.getOrNull(5).orEmpty()
            if (medicine.isBlank() || times.isEmpty() || isExpired(endDate)) {
                legacy.edit().remove(id).apply()
                return@forEach
            }
            if (current.contains(id)) {
                legacy.edit().remove(id).apply()
                return@forEach
            }
            val plan = JSONObject().put("id", id).put("ownerUserId", "").put("medicine", medicine).put("dose", dose)
                .put("times", JSONArray(times)).put("endDate", endDate).put("active", true)
            current.edit().putString(id, plan.toString()).apply()
            val scheduled = times.all { time ->
                runCatching { scheduleOne(context, id, medicine, dose, time, endDate, false, null, "") }.isSuccess
            }
            if (scheduled) legacy.edit().remove(id).apply()
            else cancel(context, id)
        }
    }

    private fun migrateLegacyDoseLog(context: Context) {
        val legacy = context.getSharedPreferences("medication_dose_log", Context.MODE_PRIVATE)
        if (legacy.all.isEmpty()) return
        val current = context.getSharedPreferences("sehati_medication_dose_log_native", Context.MODE_PRIVATE)
        val editor = current.edit()
        legacy.all.forEach { (timestamp, value) ->
            if (value is String && !current.contains(timestamp)) editor.putString(timestamp, value)
        }
        editor.apply()
        legacy.edit().clear().apply()
    }

    private fun cancelLegacyAliases(context: Context, id: String) {
        val aliases = preferences(context).all.keys.filter { it != id && it.endsWith(":$id") }
        aliases.forEach { cancel(context, it) }
    }

    fun schedule(context: Context, id: String, ownerUserId: String, medicine: String, dose: String, times: List<String>, endDate: String) {
        require(id.isNotBlank() && medicine.isNotBlank()) { "Missing medication identity" }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            throw SecurityException("Notification permission is not granted")
        }
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
            throw SecurityException("Exact alarm permission is not granted")
        }
        val valid = times.map { it.trim() }.distinct().also { values ->
            require(values.isNotEmpty() && values.all { runCatching { LocalTime.parse(it) }.isSuccess && it.matches(Regex("^([01]\\d|2[0-3]):[0-5]\\d$")) }) { "Invalid medication time" }
        }
        require(endDate.isBlank() || runCatching { LocalDate.parse(endDate) }.isSuccess) { "Invalid treatment end date" }
        migrateLegacyPlans(context)
        migrateLegacyDoseLog(context)
        cancelLegacyAliases(context, id)
        cancel(context, id)
        val plan = JSONObject().put("id", id).put("ownerUserId", ownerUserId).put("medicine", medicine).put("dose", dose)
            .put("times", JSONArray(valid)).put("endDate", endDate).put("active", true)
        preferences(context).edit().putString(id, plan.toString()).apply()
        if (isExpired(endDate)) {
            cancel(context, id)
            return
        }
        try {
            valid.forEach { scheduleOne(context, id, medicine, dose, it, endDate, false, null, ownerUserId) }
        } catch (error: Exception) {
            cancel(context, id)
            throw error
        }
    }

    fun cancel(context: Context, id: String) {
        val raw = preferences(context).getString(id, null)
        val plan = runCatching { raw?.let(::JSONObject) }.getOrNull()
        val times = plan?.optJSONArray("times") ?: JSONArray()
        for (index in 0 until times.length()) cancelPending(context, "$id${SEP}${times.optString(index)}")
        cancelPending(context, "$id${SEP}snooze")
        val activeAlarmId = context.getSharedPreferences("sehati_active_alarm_audio", Context.MODE_PRIVATE)
            .getString("planId", null)
        if (activeAlarmId == id) context.stopService(Intent(context, MedicationAlarmAudioService::class.java))
        preferences(context).edit().remove(id).apply()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(id.hashCode())
        for (index in 0 until times.length()) manager.cancel("$id${SEP}${times.optString(index)}".hashCode())
    }

    fun restore(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) return
        migrateLegacyPlans(context)
        migrateLegacyDoseLog(context)
        preferences(context).all.toMap().forEach { (id, raw) ->
            val plan = runCatching { JSONObject(raw as String) }.getOrNull() ?: return@forEach
            val endDate = plan.optString("endDate")
            if (!plan.optBoolean("active") || isExpired(endDate)) {
                cancel(context, id)
                return@forEach
            }
            val times = plan.optJSONArray("times") ?: JSONArray()
            for (index in 0 until times.length()) {
                val time = times.optString(index)
                cancelPending(context, "$id${SEP}$time")
                scheduleOne(context, id, plan.optString("medicine"), plan.optString("dose"), time, endDate, false, null, plan.optString("ownerUserId"))
            }
        }
    }

    private fun isExpired(endDate: String): Boolean {
        if (endDate.isBlank()) return false
        return runCatching { LocalDate.now(ZoneId.systemDefault()).isAfter(LocalDate.parse(endDate)) }.getOrDefault(true)
    }

    private fun requestCode(key: String) = key.hashCode()

    private fun pendingIntent(context: Context, key: String, intent: Intent, flags: Int): PendingIntent =
        PendingIntent.getBroadcast(context, requestCode(key), intent, flags or PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    private fun cancelPending(context: Context, key: String) {
        val intent = Intent(context, MedicationAlarmReceiver::class.java)
        val pending = PendingIntent.getBroadcast(context, requestCode(key), intent, PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE) ?: return
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending)
        pending.cancel()
    }

    private fun scheduleOne(context: Context, id: String, medicine: String, dose: String, time: String, endDate: String, snooze: Boolean, triggerAt: Long?, ownerUserId: String) {
        val key = if (snooze) "$id${SEP}snooze" else "$id${SEP}$time"
        val intent = Intent(context, MedicationAlarmReceiver::class.java).apply {
            action = if (snooze) ACTION_SNOOZE_ALARM else ACTION_MEDICATION_ALARM
            putExtra("planId", id); putExtra("medicine", medicine); putExtra("dose", dose)
            putExtra("time", time); putExtra("endDate", endDate); putExtra("snooze", snooze); putExtra("ownerUserId", ownerUserId)
        }
        val pending = pendingIntent(context, key, intent, 0)
        val whenMillis = triggerAt ?: Calendar.getInstance().apply {
            val parts = time.split(":")
            set(Calendar.HOUR_OF_DAY, parts[0].toInt()); set(Calendar.MINUTE, parts[1].toInt())
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }.timeInMillis
        val scheduledDate = java.time.Instant.ofEpochMilli(whenMillis).atZone(ZoneId.systemDefault()).toLocalDate()
        if (endDate.isNotBlank() && scheduledDate.isAfter(LocalDate.parse(endDate))) return
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarm.canScheduleExactAlarms()) {
            throw SecurityException("Exact alarm permission is not granted")
        }
        alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMillis, pending)
    }

    internal fun onAlarm(context: Context, intent: Intent) {
        val id = intent.getStringExtra("planId").orEmpty()
        val medicine = intent.getStringExtra("medicine").orEmpty()
        val dose = intent.getStringExtra("dose").orEmpty()
        val time = intent.getStringExtra("time").orEmpty()
        val endDate = intent.getStringExtra("endDate").orEmpty()
        val ownerUserId = intent.getStringExtra("ownerUserId").orEmpty()
        val snooze = intent.getBooleanExtra("snooze", false)
        if (id.isBlank() || medicine.isBlank()) return
        val plan = runCatching { preferences(context).getString(id, null)?.let(::JSONObject) }.getOrNull() ?: return
        val currentEndDate = plan.optString("endDate")
        val currentMedicine = plan.optString("medicine", medicine)
        val currentDose = plan.optString("dose", dose)
        if (plan.optString("ownerUserId") != ownerUserId) return
        if (!plan.optBoolean("active") || isExpired(currentEndDate) ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED)) {
            cancel(context, id)
            return
        }
        if (!snooze && time.isNotBlank()) {
            // Each dose is a one-shot alarm. Re-arm only when tomorrow is within the treatment period.
            val tomorrow = Calendar.getInstance().apply {
                val parts = time.split(":")
                set(Calendar.HOUR_OF_DAY, parts[0].toInt()); set(Calendar.MINUTE, parts[1].toInt())
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0); add(Calendar.DAY_OF_YEAR, 1)
            }.timeInMillis
            runCatching { scheduleOne(context, id, currentMedicine, currentDose, time, currentEndDate, false, tomorrow, ownerUserId) }
        }
        startAlarmAudio(context, id, currentMedicine, currentDose, time, ownerUserId)
        showAlarm(context, id, currentMedicine, currentDose, time, ownerUserId)
    }

    internal fun buildAlarmNotification(context: Context, id: String, medicine: String, dose: String, time: String, ownerUserId: String): Notification {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && manager.getNotificationChannel(CHANNEL) == null) {
            val channel = NotificationChannel(CHANNEL, "منبّه الأدوية", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "منبّه محلي لمواعيد الأدوية"
                setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
                    AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 800, 300, 800, 300, 800)
            }
            manager.createNotificationChannel(channel)
        }
        val open = PendingIntent.getActivity(context, 9011, Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        fun action(action: String): PendingIntent {
            val actionIntent = Intent(context, MedicationAlarmReceiver::class.java).apply {
                this.action = action; putExtra("planId", id); putExtra("medicine", medicine)
                putExtra("dose", dose); putExtra("time", time); putExtra("ownerUserId", ownerUserId)
            }
            return PendingIntent.getBroadcast(context, (id + action).hashCode(), actionIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(context, CHANNEL)
            else Notification.Builder(context)
        val alarmScreen = Intent(context, MedicationAlarmActivity::class.java).apply {
            putExtra("planId", id); putExtra("medicine", medicine); putExtra("dose", dose); putExtra("time", time); putExtra("ownerUserId", ownerUserId)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val fullScreen = PendingIntent.getActivity(context, (id + time + "fullscreen").hashCode(), alarmScreen,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        builder.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setCategory(Notification.CATEGORY_ALARM).setPriority(Notification.PRIORITY_MAX)
            .setContentTitle("حان موعد جرعتك 💊").setContentText("$medicine — $dose")
            .setStyle(Notification.BigTextStyle().bigText("حان وقت تناول $medicine. الجرعة: $dose"))
            .setContentIntent(open).setFullScreenIntent(fullScreen, true).setOngoing(true).setAutoCancel(false)
            .addAction(android.R.drawable.checkbox_on_background, "تم تناولها", action(ACTION_TAKEN))
            .addAction(android.R.drawable.ic_lock_idle_alarm, "تأجيل 10 دقائق", action(ACTION_SNOOZE))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) builder.setVisibility(Notification.VISIBILITY_PRIVATE)
        return builder.build()
    }

    private fun showAlarm(context: Context, id: String, medicine: String, dose: String, time: String, ownerUserId: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify("$id${SEP}$time".hashCode(), buildAlarmNotification(context, id, medicine, dose, time, ownerUserId))
    }

    private fun startAlarmAudio(context: Context, id: String, medicine: String, dose: String, time: String, ownerUserId: String) {
        val intent = Intent(context, MedicationAlarmAudioService::class.java).apply {
            putExtra("planId", id); putExtra("medicine", medicine); putExtra("dose", dose); putExtra("time", time); putExtra("ownerUserId", ownerUserId)
        }
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent)
            else context.startService(intent)
        }
    }

    fun clearUserData(context: Context, ownerUserId: String) {
        if (ownerUserId.isBlank()) return
        val ownedPlanIds = preferences(context).all.entries.mapNotNull { entry ->
            val raw = entry.value as? String ?: return@mapNotNull null
            val plan = runCatching { JSONObject(raw) }.getOrNull() ?: return@mapNotNull null
            entry.key.takeIf { plan.optString("ownerUserId") == ownerUserId }
        }
        ownedPlanIds.forEach { cancel(context, it) }
        val logs = context.getSharedPreferences("sehati_medication_dose_log_native", Context.MODE_PRIVATE)
        val editor = logs.edit()
        logs.all.forEach { (timestamp, raw) ->
            val owner = (raw as? String)?.split("|")?.getOrNull(4).orEmpty()
            if (owner == ownerUserId) editor.remove(timestamp)
        }
        editor.apply()
    }

    fun doseLog(context: Context, ownerUserId: String): List<Map<String, String>> {
        if (ownerUserId.isBlank()) return emptyList()
        migrateLegacyDoseLog(context)
        val prefs = context.getSharedPreferences("sehati_medication_dose_log_native", Context.MODE_PRIVATE)
        return prefs.all.entries.sortedByDescending { it.key.toLongOrNull() ?: 0L }.mapNotNull { entry ->
            val parts = (entry.value as? String)?.split("|") ?: return@mapNotNull null
            mapOf(
                "at" to (entry.key.toLongOrNull()?.let { java.time.Instant.ofEpochMilli(it).toString() } ?: ""),
                "action" to parts.getOrElse(0) { "" },
                "medicine" to parts.getOrElse(1) { "" },
                "dose" to parts.getOrElse(2) { "" },
                "time" to parts.getOrElse(3) { "" },
                "ownerUserId" to parts.getOrElse(4) { "" }
            ).takeIf { it["ownerUserId"] == ownerUserId }
        }.take(100)
    }

    fun handleAction(context: Context, intent: Intent) {
        val id = intent.getStringExtra("planId").orEmpty()
        val action = intent.action.orEmpty()
        if (id.isBlank()) return
        val medicine = intent.getStringExtra("medicine").orEmpty()
        val dose = intent.getStringExtra("dose").orEmpty()
        val time = intent.getStringExtra("time").orEmpty()
        val ownerUserId = intent.getStringExtra("ownerUserId").orEmpty()
        if (action == ACTION_TAKEN || action == ACTION_SNOOZE) {
            val raw = preferences(context).getString(id, null)
            val plan = runCatching { raw?.let(::JSONObject) }.getOrNull()
            if (plan?.optString("ownerUserId") != ownerUserId) return
            val actionKey = if (action == ACTION_TAKEN) "taken" else "snooze"
            val logs = context.getSharedPreferences("sehati_medication_dose_log_native", Context.MODE_PRIVATE)
            logs.edit().putString(System.currentTimeMillis().toString(), "$actionKey|$medicine|$dose|$time|$ownerUserId").apply()
            if (action == ACTION_SNOOZE) {
                val endDate = plan.optString("endDate")
                if (plan.optBoolean("active") && !isExpired(endDate)) {
                    scheduleOne(context, id, medicine, dose, time, endDate, true, System.currentTimeMillis() + 10 * 60 * 1000L, ownerUserId)
                }
            }
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.cancel("$id${SEP}$time".hashCode())
            context.sendBroadcast(Intent(ACTION_DISMISS_RINGING).setPackage(context.packageName))
            context.stopService(Intent(context, MedicationAlarmAudioService::class.java))
        }
    }

    const val ACTION_MEDICATION_ALARM = "com.sehati.app.MEDICATION_ALARM"
    const val ACTION_SNOOZE_ALARM = "com.sehati.app.MEDICATION_SNOOZE_ALARM"
    const val ACTION_TAKEN = "com.sehati.app.MEDICATION_TAKEN"
    const val ACTION_SNOOZE = "com.sehati.app.MEDICATION_SNOOZE"
    const val ACTION_DISMISS_RINGING = "com.sehati.app.MEDICATION_DISMISS_RINGING"
}

class MedicationAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == MedicationAlarmScheduler.ACTION_TAKEN ||
            intent.action == MedicationAlarmScheduler.ACTION_SNOOZE) {
            MedicationAlarmScheduler.handleAction(context, intent)
        } else {
            MedicationAlarmScheduler.onAlarm(context, intent)
        }
    }
}

class MedicationAlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED,
            "android.intent.action.TIMEZONE_OFFSET_CHANGED",
            Intent.ACTION_DATE_CHANGED, "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON" -> MedicationAlarmScheduler.restore(context)
        }
    }
}


/** Lock-screen alarm surface. Audio loops while this alarm screen remains active. */
class MedicationAlarmActivity : Activity() {
    private var planId: String = ""
    private var medicine: String = ""
    private var dose: String = ""
    private var time: String = ""
    private var ownerUserId: String = ""
    private var detailsView: TextView? = null
    private val dismissReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            finish()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        readAlarmIntent(intent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(dismissReceiver, android.content.IntentFilter(MedicationAlarmScheduler.ACTION_DISMISS_RINGING), Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(dismissReceiver, android.content.IntentFilter(MedicationAlarmScheduler.ACTION_DISMISS_RINGING))
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(32, 48, 32, 48)
            setBackgroundColor(android.graphics.Color.rgb(20, 22, 28))
        }
        root.addView(TextView(this).apply {
            text = "حان موعد جرعتك 💊"
            textSize = 28f
            setTextColor(android.graphics.Color.WHITE)
            gravity = Gravity.CENTER
        })
        detailsView = TextView(this).apply {
            text = "$medicine\\n$dose\\n$time"
            textSize = 20f
            setTextColor(android.graphics.Color.LTGRAY)
            gravity = Gravity.CENTER
            setPadding(0, 24, 0, 36)
        }
        root.addView(detailsView)
        root.addView(Button(this).apply {
            text = "تم تناول الجرعة"
            setOnClickListener { finishAlarm(MedicationAlarmScheduler.ACTION_TAKEN) }
        }, LinearLayout.LayoutParams(-1, -2))
        root.addView(Button(this).apply {
            text = "تأجيل 10 دقائق"
            setOnClickListener { finishAlarm(MedicationAlarmScheduler.ACTION_SNOOZE) }
        }, LinearLayout.LayoutParams(-1, -2))
        setContentView(root)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        readAlarmIntent(intent)
        detailsView?.text = "$medicine\\n$dose\\n$time"
    }

    private fun readAlarmIntent(intent: Intent?) {
        planId = intent?.getStringExtra("planId").orEmpty()
        medicine = intent?.getStringExtra("medicine").orEmpty()
        dose = intent?.getStringExtra("dose").orEmpty()
        time = intent?.getStringExtra("time").orEmpty()
        ownerUserId = intent?.getStringExtra("ownerUserId").orEmpty()
    }

    private fun finishAlarm(action: String) {
        sendBroadcast(Intent(this, MedicationAlarmReceiver::class.java).apply {
            this.action = action
            putExtra("planId", planId); putExtra("medicine", medicine)
            putExtra("dose", dose); putExtra("time", time); putExtra("ownerUserId", ownerUserId)
        })
        finish()
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        // The alarm must be acknowledged or snoozed using an explicit action.
    }

    override fun onDestroy() {
        runCatching { unregisterReceiver(dismissReceiver) }
        super.onDestroy()
    }
}


/** Keeps the alarm tone looping independently of the Activity until a dose action is chosen. */
class MedicationAlarmAudioService : Service() {
    private var player: MediaPlayer? = null
    private val state by lazy { getSharedPreferences("sehati_active_alarm_audio", Context.MODE_PRIVATE) }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent != null) {
            state.edit()
                .putString("planId", intent.getStringExtra("planId").orEmpty())
                .putString("medicine", intent.getStringExtra("medicine").orEmpty())
                .putString("dose", intent.getStringExtra("dose").orEmpty())
                .putString("time", intent.getStringExtra("time").orEmpty())
                .putString("ownerUserId", intent.getStringExtra("ownerUserId").orEmpty())
                .apply()
        }
        val id = intent?.getStringExtra("planId") ?: state.getString("planId", "").orEmpty()
        val medicine = intent?.getStringExtra("medicine") ?: state.getString("medicine", "").orEmpty()
        val dose = intent?.getStringExtra("dose") ?: state.getString("dose", "").orEmpty()
        val time = intent?.getStringExtra("time") ?: state.getString("time", "").orEmpty()
        val ownerUserId = intent?.getStringExtra("ownerUserId") ?: state.getString("ownerUserId", "").orEmpty()
        if (id.isBlank() || medicine.isBlank()) {
            stopSelf()
            return START_NOT_STICKY
        }
        return try {
            val notification = MedicationAlarmScheduler.buildAlarmNotification(this, id, medicine, dose, time, ownerUserId)
            val notificationId = "$id|$time".hashCode()
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(notificationId, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED)
            } else {
                startForeground(notificationId, notification)
            }
            startLoopingAlarm()
            START_STICKY
        } catch (_: Exception) {
            stopSelf()
            START_NOT_STICKY
        }
    }

    private fun startLoopingAlarm() {
        stopLoopingAlarm()
        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: return
        player = MediaPlayer().apply {
            setDataSource(this@MedicationAlarmAudioService, uri)
            setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
            isLooping = true
            prepare()
            start()
        }
    }

    private fun stopLoopingAlarm() {
        runCatching { player?.stop() }
        runCatching { player?.release() }
        player = null
    }

    override fun onDestroy() {
        stopLoopingAlarm()
        state.edit().clear().apply()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): android.os.IBinder? = null
}
