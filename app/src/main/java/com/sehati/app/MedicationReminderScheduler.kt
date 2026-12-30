package com.sehati.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

object MedicationReminderScheduler {
    private const val PREFS = "medication_local_reminders"
    private const val CHANNEL_PREFIX = "medication_daily_"
    private const val SEP = "\u001f"

    fun canScheduleExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return alarm.canScheduleExactAlarms()
    }

    private fun setMedicationAlarm(context: Context, alarm: AlarmManager, triggerAt: Long, pending: PendingIntent) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarm.canScheduleExactAlarms()) {
                    alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
                    return
                }
            } catch (_: SecurityException) {
                // Permission may be revoked between checking and scheduling. Keep a local fallback.
            }
        }
        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
    }

    fun schedule(context: Context, id: String, medicine: String, dose: String, time: String) =
        schedule(context, id, medicine, dose, listOf(time), "")

    fun schedule(context: Context, id: String, medicine: String, dose: String, times: List<String>, soundUri: String, endDate: String = "") {
        if (id.isBlank() || medicine.isBlank()) return
        val validTimes = times.map { it.trim() }
            .filter { Regex("^([01]\\d|2[0-3]):[0-5]\\d$").matches(it) }
            .distinct()
        if (validTimes.isEmpty()) return
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val old = prefs.getString(id, null)?.split(SEP).orEmpty()
        // Cancel previous dose alarms before replacing the schedule.
        old.getOrNull(3)?.split(",")?.forEach { cancelAlarm(context, "$id|$it") }
        validTimes.forEach { time -> scheduleOne(context, id, medicine, dose, time, soundUri, endDate) }
        prefs.edit().putString(id, listOf(medicine, dose, soundUri, validTimes.joinToString(","), "1", endDate).joinToString(SEP)).apply()
    }

    private fun scheduleOne(context: Context, id: String, medicine: String, dose: String, time: String, soundUri: String, endDate: String) {
        val parts = time.split(":")
        val hour = parts[0].toInt()
        val minute = parts[1].toInt()
        val next = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour); set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        if (endDate.isNotBlank()) {
            val scheduledDate = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(next.timeInMillis))
            if (scheduledDate > endDate) return
        }
        val doseId = "$id|$time"
        val intent = Intent(context, MedicationReminderReceiver::class.java).apply {
            putExtra("id", doseId); putExtra("planId", id)
            putExtra("medicine", medicine); putExtra("dose", dose)
            putExtra("time", time); putExtra("soundUri", soundUri); putExtra("endDate", endDate)
        }
        val pending = PendingIntent.getBroadcast(context, doseId.hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        setMedicationAlarm(context, alarm, next.timeInMillis, pending)
    }

    fun cancel(context: Context, id: String) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val values = prefs.getString(id, null)?.split(SEP).orEmpty()
        values.getOrNull(3)?.split(",")?.forEach { cancelAlarm(context, "$id|$it") }
        // Also cancel the legacy one-time alarm.
        cancelAlarm(context, id)
        prefs.edit().remove(id).apply()
    }

    private fun cancelAlarm(context: Context, key: String) {
        val pending = PendingIntent.getBroadcast(context, key.hashCode(),
            Intent(context, MedicationReminderReceiver::class.java),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE) ?: return
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending)
        pending.cancel()
    }

    fun cancelAll(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).all.keys.toList().forEach { cancel(context, it) }
    }

    fun restore(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).all.forEach { (id, raw) ->
            val values = (raw as? String)?.split(SEP) ?: return@forEach
            if (values.size >= 5 && values[4] == "1") {
                val endDate = values.getOrNull(5).orEmpty()
                if (isPastEndDate(endDate)) cancel(context, id)
                else schedule(context, id, values[0], values[1], values[3].split(","), values[2], endDate)
            } else if (values.size == 3) {
                schedule(context, id, values[0], values[1], values[2])
            }
        }
    }

    internal fun isPastEndDate(endDate: String): Boolean {
        if (endDate.isBlank()) return false
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        return endDate < today
    }

    internal fun channelId(soundUri: String) = CHANNEL_PREFIX + soundUri.hashCode().toUInt().toString(16)
}

class MedicationReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action.orEmpty()
        val medicine = intent.getStringExtra("medicine").orEmpty()
        val dose = intent.getStringExtra("dose").orEmpty()
        val id = intent.getStringExtra("id").orEmpty()
        val planId = intent.getStringExtra("planId").orEmpty()
        val time = intent.getStringExtra("time").orEmpty()
        val soundUri = intent.getStringExtra("soundUri").orEmpty()
        val endDate = intent.getStringExtra("endDate").orEmpty()
        if (action == ACTION_TAKEN || action == ACTION_SNOOZE) {
            val label = if (action == ACTION_TAKEN) "تم تناول الجرعة" else "تم تأجيل الجرعة 10 دقائق"
            context.getSharedPreferences("medication_dose_log", Context.MODE_PRIVATE).edit()
                .putString("${System.currentTimeMillis()}", "$label|$medicine|$dose|$time").apply()
            if (action == ACTION_SNOOZE) {
                val later = Intent(context, MedicationReminderReceiver::class.java).apply {
                    putExtras(intent); this.action = ACTION_REMIND
                }
                val pi = PendingIntent.getBroadcast(context, (id + "|snooze").hashCode(), later,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    try {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarm.canScheduleExactAlarms())
                            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 10 * 60 * 1000, pi)
                        else alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 10 * 60 * 1000, pi)
                    } catch (_: SecurityException) {
                        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 10 * 60 * 1000, pi)
                    }
                } else alarm.set(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 10 * 60 * 1000, pi)
            }
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id.hashCode())
            return
        }
        if (medicine.isBlank() || id.isBlank()) return
        if (MedicationReminderScheduler.isPastEndDate(endDate)) {
            MedicationReminderScheduler.cancel(context, planId)
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id.hashCode())
            return
        }

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = MedicationReminderScheduler.channelId(soundUri)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val sound = soundUri.takeIf { it.isNotBlank() }?.let(Uri::parse)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            manager.createNotificationChannel(NotificationChannel(channel, "تذكيرات الأدوية", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "تنبيهات مواعيد الأدوية"
                setSound(sound, android.media.AudioAttributes.Builder()
                    .setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION).build())
            })
        }
        val openApp = PendingIntent.getActivity(context, 7001,
            Intent(context, MainActivity::class.java).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        fun actionIntent(action: String): PendingIntent {
            val actionIntent = Intent(context, MedicationReminderReceiver::class.java).apply {
                putExtras(intent); this.action = action
            }
            return PendingIntent.getBroadcast(context, (id + action).hashCode(), actionIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(context, channel)
            else @Suppress("DEPRECATION") Notification.Builder(context)
        val notification = builder.setSmallIcon(R.drawable.ic_stat_sehati)
            .setColor(android.graphics.Color.rgb(229, 23, 31))
            .setSubText("الطريق الصحي")
            .setContentTitle("حان موعد جرعتك 💊")
            .setContentText("$medicine — $dose")
            .setStyle(Notification.BigTextStyle().bigText("حان وقت تناول $medicine. الجرعة: $dose"))
            .setContentIntent(openApp).setAutoCancel(false)
            .addAction(android.R.drawable.checkbox_on_background, "تم تناولها", actionIntent(ACTION_TAKEN))
            .addAction(android.R.drawable.ic_lock_idle_alarm, "غفوة 10 دقائق", actionIntent(ACTION_SNOOZE))
            .build()
        manager.notify(id.hashCode(), notification)
        if (time.isNotBlank()) {
            val all = context.getSharedPreferences("medication_local_reminders", Context.MODE_PRIVATE)
            val values = all.getString(planId, null)?.split("\u001f").orEmpty()
            if (values.size >= 5) {
                val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
                if (endDate.isBlank() || today < endDate) {
                    val parts = time.split(":")
                    val next = Calendar.getInstance().apply {
                        set(Calendar.HOUR_OF_DAY, parts[0].toInt()); set(Calendar.MINUTE, parts[1].toInt())
                        set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0); add(Calendar.DAY_OF_YEAR, 1)
                    }
                    val nextIntent = Intent(context, MedicationReminderReceiver::class.java).apply {
                        putExtra("id", id); putExtra("planId", planId); putExtra("medicine", medicine)
                        putExtra("dose", dose); putExtra("time", time); putExtra("soundUri", soundUri); putExtra("endDate", endDate)
                    }
                    val pi = PendingIntent.getBroadcast(context, id.hashCode(), nextIntent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                    val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                    if (endDate.isBlank() || SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(next.timeInMillis)) <= endDate) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarm.canScheduleExactAlarms())
                                    alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, pi)
                                else alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, pi)
                            } catch (_: SecurityException) {
                                alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, pi)
                            }
                        } else alarm.set(AlarmManager.RTC_WAKEUP, next.timeInMillis, pi)
                    }
                }
            } else MedicationReminderScheduler.schedule(context, id.substringBefore("|"), medicine, dose, time)
        }
    }
    companion object {
        const val ACTION_TAKEN = "com.sehati.app.MEDICATION_TAKEN"
        const val ACTION_SNOOZE = "com.sehati.app.MEDICATION_SNOOZE"
        const val ACTION_REMIND = "com.sehati.app.MEDICATION_REMIND"
    }
}

class MedicationReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == Intent.ACTION_TIME_CHANGED ||
            intent.action == Intent.ACTION_TIMEZONE_CHANGED ||
            intent.action == AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED) {
            MedicationReminderScheduler.restore(context)
        }
    }
}
