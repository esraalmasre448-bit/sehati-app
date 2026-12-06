package com.sehati.app

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.content.pm.PackageManager
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material3.OutlinedButton
import androidx.compose.ui.platform.LocalContext
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.snapshots.SnapshotStateMap
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.google.firebase.Timestamp

data class Notif(val key: String, val title: String, val body: String, val ts: Long, val urgent: Boolean)

class NotifState(val items: List<Notif>, val loaded: Boolean)

fun loadSeen(ctx: Context, uid: String): Set<String>? =
    ctx.getSharedPreferences("sehati_notif", Context.MODE_PRIVATE).getStringSet("seen_$uid", null)

fun saveSeen(ctx: Context, uid: String, keys: Set<String>) {
    ctx.getSharedPreferences("sehati_notif", Context.MODE_PRIVATE)
        .edit().putStringSet("seen_$uid", keys.toSet()).apply()
}

fun toneSetting(ctx: Context): String =
    ctx.getSharedPreferences("sehati_notif", Context.MODE_PRIVATE).getString("tone", "default") ?: "default"

fun saveTone(ctx: Context, v: String) {
    ctx.getSharedPreferences("sehati_notif", Context.MODE_PRIVATE).edit().putString("tone", v).apply()
}

fun toneUri(ctx: Context): Uri? {
    val v = toneSetting(ctx)
    return when (v) {
        "silent" -> null
        "default" -> RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        else -> Uri.parse(v)
    }
}

fun toneLabel(ctx: Context): String {
    return try {
        val u = toneUri(ctx) ?: return "بدون صوت"
        val t = RingtoneManager.getRingtone(ctx, u)?.getTitle(ctx)
        if (toneSetting(ctx) == "default") "الافتراضية" else (t ?: "مخصصة")
    } catch (e: Exception) { "الافتراضية" }
}

fun playTone(ctx: Context) {
    try {
        val u = toneUri(ctx) ?: return
        RingtoneManager.getRingtone(ctx, u)?.play()
    } catch (e: Exception) { }
}

private fun notificationChannelForTone(ctx: Context): String {
    val setting = toneSetting(ctx)
    val channelId = "sehati_general_" + setting.hashCode().toUInt().toString(16)
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        val manager = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        if (manager.getNotificationChannel(channelId) == null) {
            val channel = android.app.NotificationChannel(channelId, "إشعارات الطريق الصحي", android.app.NotificationManager.IMPORTANCE_HIGH).apply {
                description = "تنبيهات المواعيد والدور والرسائل والوصفات الطبية"
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 350, 180, 350)
                setShowBadge(true)
                val sound = toneUri(ctx)
                if (sound == null) setSound(null, null)
                else setSound(sound, android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION).setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
            }
            manager.createNotificationChannel(channel)
        }
    }
    return channelId
}
private fun postLocalNotification(ctx: Context, id: Int, title: String, body: String) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
        ContextCompat.checkSelfPermission(ctx, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
    ) return
    val intent = Intent(ctx, MainActivity::class.java).apply {
        flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
    }
    val pending = PendingIntent.getActivity(
        ctx, id, intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
    val notification = NotificationCompat.Builder(ctx, notificationChannelForTone(ctx))
        .setSmallIcon(R.drawable.ic_stat_sehati)
        .setLargeIcon(BitmapFactory.decodeResource(ctx.resources, R.drawable.ic_launcher))
        .setColor(android.graphics.Color.rgb(229, 23, 31))
        .setSubText("الطريق الصحي")
        .setContentTitle(title)
        .setContentText(body)
        .setContentIntent(pending)
        .setAutoCancel(true)
        .setPriority(NotificationCompat.PRIORITY_HIGH)
        .setCategory(NotificationCompat.CATEGORY_STATUS)
        .build()
    NotificationManagerCompat.from(ctx).notify(id, notification)
}

@Composable
fun rememberNotifs(uid: String, type: String): NotifState {
    val isDoc = type == "doctor" || type == "clinic"
    val ready = uid.isNotEmpty() && type.isNotEmpty()
    var appts by remember(uid, type) { mutableStateOf(listOf<Map<String, Any?>>()) }
    var prescriptions by remember(uid, type) { mutableStateOf(listOf<Map<String, Any?>>()) }
    var prescriptionsLoaded by remember(uid, type) { mutableStateOf(isDoc) }
    var conversations by remember(uid, type) { mutableStateOf(listOf<Map<String, Any?>>()) }
    var conversationsLoaded by remember(uid, type) { mutableStateOf(false) }
    var loaded by remember(uid, type) { mutableStateOf(false) }
    val queues: SnapshotStateMap<String, Long> = remember(uid, type) { mutableStateMapOf() }
    val today = remember { todayKey() }

    DisposableEffect(uid, type) {
        if (!ready) return@DisposableEffect onDispose { }
        val field = if (isDoc) "doctorId" else "patientId"
        val reg = bDb.collection("appointments").whereEqualTo(field, uid).limit(100)
            .addSnapshotListener { s, e ->
                if (e == null) {
                    appts = s?.documents?.map { it.data.orEmpty() + ("id" to it.id) }.orEmpty()
                    loaded = true
                }
            }
        val rxReg = if (!isDoc) {
            bDb.collection("prescriptions").whereEqualTo("patientId", uid).limit(200)
                .addSnapshotListener { s, e ->
                    prescriptions = if (e == null) {
                        s?.documents?.map { it.data.orEmpty() + ("id" to it.id) }.orEmpty()
                    } else emptyList()
                    prescriptionsLoaded = true
                }
        } else null
        val convField = if (isDoc) "doctorId" else "patientId"
        val convReg = bDb.collection("conversations").whereEqualTo(convField, uid).limit(100)
            .addSnapshotListener { s, e ->
                conversations = if (e == null) {
                    s?.documents?.map { it.data.orEmpty() + ("id" to it.id) }.orEmpty()
                } else emptyList()
                conversationsLoaded = true
            }
        onDispose { reg.remove(); rxReg?.remove(); convReg.remove() }
    }

    val queueIds = if (isDoc) emptyList() else appts
        .filter { it["date"] == today && it["status"] == "CONFIRMED" }
        .map { "${it["doctorId"]}_$today" }
        .distinct().sorted()

    DisposableEffect(queueIds.joinToString(",")) {
        val regs = queueIds.map { qid ->
            bDb.collection("queues").document(qid).addSnapshotListener { s, _ ->
                queues[qid] = s?.getLong("current") ?: 0L
            }
        }
        onDispose { regs.forEach { it.remove() } }
    }

    if (!ready) return NotifState(emptyList(), false)

    val out = mutableListOf<Notif>()
    for (a in appts) {
        val id = a["id"].toString()
        val ts = (a["createdAt"] as? Timestamp)?.toDate()?.time ?: 0L
        val status = a["status"]
        val date = a["date"]?.toString().orEmpty()
        val time = a["time"]?.toString().orEmpty()
        val number = (a["number"] as? Number)?.toLong() ?: 0L
        if (isDoc) {
            val who = a["patientName"]?.toString().orEmpty()
            if (status == "PENDING") {
                out.add(Notif("$id:P", "طلب حجز جديد", "رقم $number - $who - $date الساعة $time", ts, false))
            } else if (status == "CONFIRMED") {
                out.add(Notif("$id:C", "حجز جديد", "رقم $number - $who - $date الساعة $time", ts, false))
            } else if (status == "CANCELLED") {
                out.add(Notif("$id:X", "حجز ملغى", "$who - $date الساعة $time", ts, false))
            }
        } else {
            val doc = a["doctorName"]?.toString().orEmpty()
            when (status) {
                "CONFIRMED" -> {
                    out.add(Notif("$id:C", "تم تأكيد حجزك", "$doc - $date الساعة $time - رقمك $number", ts, false))
                    val cur = queues["${a["doctorId"]}_$today"]
                    if (date == today && cur != null) {
                        val ahead = number - cur - 1
                        if (cur == number) {
                            out.add(Notif("$id:now", "حان دورك", "تفضّل بالدخول إلى $doc", System.currentTimeMillis(), true))
                        } else if (cur < number && ahead in 0L..2L) {
                            val txt = if (ahead == 0L) "أنت التالي عند $doc" else "بقي $ahead قبلك عند $doc"
                            out.add(Notif("$id:near$ahead", "دورك قريب", txt, System.currentTimeMillis(), true))
                        }
                    }
                }
                "CANCELLED" -> out.add(Notif("$id:X", "موعد ملغى", "موعدك عند $doc بتاريخ $date أُلغي", ts, false))
                "DONE" -> out.add(Notif("$id:D", "اكتملت زيارتك", "زيارتك عند $doc بتاريخ $date", ts, false))
            }
        }
    }
    for (conversation in conversations) {
        val senderId = conversation["lastSenderId"]?.toString().orEmpty()
        val message = conversation["lastMessage"]?.toString().orEmpty()
        if (senderId.isNotBlank() && senderId != uid && message.isNotBlank()) {
            val id = conversation["id"]?.toString().orEmpty()
            val other = if (isDoc) conversation["patientName"]?.toString().orEmpty()
                else conversation["doctorName"]?.toString().orEmpty()
            val ts = (conversation["lastAt"] as? Timestamp)?.toDate()?.time ?: 0L
            out.add(
                Notif(
                    "message:$id:$ts",
                    "رسالة جديدة من ${other.ifBlank { "مستخدم" }}",
                    message,
                    ts,
                    false
                )
            )
        }
    }
    if (!isDoc) {
        for (p in prescriptions) {
            val id = p["id"]?.toString().orEmpty()
            val kind = p["kind"]?.toString()
            val doctor = p["doctorName"]?.toString().orEmpty().ifBlank { "طبيبك" }
            val ts = (p["createdAt"] as? Timestamp)?.toDate()?.time ?: 0L
            out.add(
                Notif(
                    "prescription:$id",
                    if (kind == "lab") "طلب تحاليل جديد" else "وصفة طبية جديدة",
                    "أرسل $doctor مستنداً طبياً جديداً. افتح وصفاتك الطبية للاطلاع عليه.",
                    ts,
                    false
                )
            )
        }
    }
    val ctx = LocalContext.current
    val keysNow = out.map { it.key }.toSet()
    val notifiedPrefs = remember(uid, type) {
        ctx.getSharedPreferences("sehati_notif", Context.MODE_PRIVATE)
    }
    val notifiedKey = "notified_${uid}_${type}"
    LaunchedEffect(keysNow, loaded, prescriptionsLoaded, conversationsLoaded) {
        if (!loaded || !prescriptionsLoaded || !conversationsLoaded) return@LaunchedEffect

        // Persist handled notification keys to prevent repeated sounds when
        // navigating between screens, recreating composables, or reopening the app.
        val saved = notifiedPrefs.getStringSet(notifiedKey, null)
        val previous = saved?.toSet()
        if (previous == null) {
            notifiedPrefs.edit().putStringSet(notifiedKey, keysNow).apply()
            return@LaunchedEffect
        }

        val added = keysNow - previous
        val allHandled = previous + keysNow
        notifiedPrefs.edit()
            .putStringSet(notifiedKey, allHandled.toList().takeLast(600).toSet())
            .apply()

        // Chat messages arrive through FCM; do not duplicate them locally.
        val localAdded = if (AppVisibility.foreground) added.filterNot {
            it.startsWith("message:") ||
                (isDoc && it.endsWith(":C") && previous.contains(it.removeSuffix(":C") + ":P"))
        } else emptyList()
        if (localAdded.isNotEmpty()) {
            localAdded.forEach { key ->
                out.firstOrNull { it.key == key }?.let { item ->
                    postLocalNotification(ctx, key.hashCode(), item.title, item.body)
                }
            }
        }
    }
    return NotifState(out.sortedByDescending { it.ts }, loaded)
}

@Composable
fun NotifTab(items: List<Notif>, fresh: Set<String>) {
    val ctx = LocalContext.current
    var label by remember { mutableStateOf(toneLabel(ctx)) }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { r ->
        if (r.resultCode == Activity.RESULT_OK) {
            @Suppress("DEPRECATION")
            val u: Uri? = r.data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            saveTone(ctx, if (u == null) "silent" else u.toString())
            label = toneLabel(ctx)
        }
    }
    LazyColumn(
        Modifier.fillMaxSize().background(BBg).padding(horizontal = 16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
        contentPadding = PaddingValues(vertical = 16.dp)
    ) {
        item { Text("الإشعارات", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Color.White) }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("نغمة الإشعار: $label", color = BMuted)
                OutlinedButton(
                    onClick = {
                        val i = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, true)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "نغمة الإشعار")
                        val cur = toneUri(ctx)
                        if (cur != null) i.putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, cur)
                        picker.launch(i)
                    },
                    modifier = Modifier.fillMaxWidth().height(48.dp)
                ) { Text("تغيير النغمة", color = Color.White) }
            }
        }
        if (items.isEmpty()) {
            item { Text("لا توجد إشعارات حاليًا.", color = BMuted) }
        }
        items(items, key = { it.key }) { n ->
            val isNew = n.key in fresh
            val edge = if (n.urgent) BGreen else if (isNew) BRed else BLine
            Column(
                Modifier.fillMaxWidth().background(BCard, RoundedCornerShape(14.dp))
                    .border(1.dp, edge, RoundedCornerShape(14.dp)).padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                Text(
                    n.title, fontWeight = FontWeight.Bold, fontSize = 16.sp,
                    color = if (n.urgent) BGreen else Color.White
                )
                Text(n.body, color = BMuted)
            }
        }
    }
}
