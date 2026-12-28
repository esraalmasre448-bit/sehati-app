package com.sehati.app

import android.os.Handler
import android.os.Looper

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.google.firebase.firestore.FieldValue
import java.util.Calendar

private fun qNum(v: Any?): Int? = (v as? Number)?.toInt()
private fun qTime(m: Int): String = "%02d:%02d".format(m / 60, m % 60)

private fun nowMinutes(): Int {
    val c = Calendar.getInstance()
    return c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)
}

private fun estimate(last: Long, current: Long, today: Boolean, startMin: Int, step: Int): Pair<Long, Int> {
    val next = last + 1
    val sched = startMin + ((next - 1) * step).toInt()
    val est = if (today) {
        val ahead = (next - 1 - current).coerceAtLeast(0)
        maxOf(sched, nowMinutes() + (ahead * step).toInt())
    } else sched
    return next to est
}

private fun bookByQueue(
    d: Map<String, Any?>, date: String, today: Boolean, note: String, visitType: String,
    beneficiaryName: String, beneficiaryRelation: String,
    onResult: (Boolean, String) -> Unit
) {
    val me = bAuth.currentUser
    if (me == null) {
        onResult(false, "سجّل الدخول أولًا")
        return
    }
    val doctorId = d["id"]?.toString().orEmpty()
    if (doctorId.isBlank()) {
        onResult(false, "تعذر تحديد الطبيب. ارجع إلى صفحة الطبيب وحاول مجدداً.")
        return
    }
    val payload = org.json.JSONObject()
        .put("doctorId", doctorId)
        .put("date", date)
        .put("visitType", visitType)
        .put("note", note.take(300))
        .put("beneficiaryName", beneficiaryName.take(100))
        .put("beneficiaryRelation", beneficiaryRelation.take(40))
        .put("isToday", today)
        .put("nowMinutes", nowMinutes())

    PushSender.bookAppointment(payload) { result, transportError ->
        if (result == null) {
            onResult(false, transportError ?: "تعذر إتمام الحجز. حاول مجدداً.")
            return@bookAppointment
        }
        val status = result.optString("status")
        val number = result.optLong("number", 0L).toString()
        val time = result.optString("time")
        when (status) {
            "OK" -> onResult(
                true,
                "تم إرسال طلب الحجز للطبيب. سيصبح موعدك مؤكداً بعد موافقته. رقم الدور المبدئي: $number — الوقت التقديري: $time بتاريخ $date"
            )
            "PENDING_EXIST" -> onResult(
                true,
                "طلبك السابق بانتظار موافقة الطبيب. رقم الدور: $number — الوقت التقديري: $time"
            )
            "EXIST" -> onResult(
                true,
                "لديك حجز مؤكد مسبقاً عند هذا الطبيب بهذا اليوم. رقمك: $number — الوقت التقريبي: $time"
            )
            "LEGACY_EXIST" -> onResult(
                false,
                "لديك موعد قديم غير مصنف عند هذا الطبيب في هذا اليوم. لتجنب تكرار الحجز، لا يمكن إضافة زيارة أخرى قبل انتهاء الموعد أو إلغائه."
            )
            "CAPACITY" -> onResult(false, "وصل الطبيب إلى الحد الأقصى للمواعيد لهذا اليوم، اختر يوماً آخر")
            "FULL" -> onResult(false, "الأدوار ممتلئة لهذا اليوم، اختر يومًا آخر")
            "DAY_OFF" -> onResult(false, "هذا اليوم ليس ضمن أيام دوام الطبيب. اختر يوماً آخر.")
            "DOCTOR_UNAVAILABLE" -> onResult(false, "الطبيب غير متاح للحجز حالياً أو انتهى اشتراكه.")
            "BLOCKED" -> onResult(false, "تعذر إنشاء الحجز بسبب حالة موعد سابق.")
            "RETRY" -> onResult(false, "هناك حجوزات متزامنة. حدّث الصفحة وحاول مرة أخرى.")
            "INVALID" -> onResult(false, "بعض بيانات الحجز غير صحيحة. راجع البيانات وحاول مجدداً.")
            "FORBIDDEN" -> onResult(false, "هذا الحساب غير مخوّل بإجراء الحجز.")
            "PAST_DATE" -> onResult(false, "التاريخ الذي اخترته أصبح بالماضي حسب توقيت العيادة. حدّث الصفحة واختر يوماً جديداً.")
            else -> onResult(false, "تعذر إتمام الحجز بأمان. حاول مرة أخرى بعد قليل.")
        }
    }
}

@Composable
fun QueueBookingScreen(d: Map<String, Any?>, onBack: () -> Unit, onDone: () -> Unit) {
    val ctx = LocalContext.current
    val doctorId = d["id"]?.toString().orEmpty()
    val days = remember(d) { workDayCalendars(workDaysOf(d)) }
    var dayIdx by remember { mutableIntStateOf(0) }
    var last by remember { mutableLongStateOf(0L) }
    var current by remember { mutableLongStateOf(0L) }
    var note by remember { mutableStateOf("") }
    var visitType by remember { mutableStateOf("CONSULTATION") }
    var familyMembers by remember { mutableStateOf<List<Pair<String, String>>>(emptyList()) }
    var selectedFamily by remember { mutableStateOf<Pair<String, String>?>(null) }
    var familyMenu by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var queueReady by remember { mutableStateOf(false) }
    var queueError by remember { mutableStateOf("") }
    var msg by remember { mutableStateOf("") }
    var done by remember { mutableStateOf(false) }
    var resultText by remember { mutableStateOf("") }
    val date = dateKey(days[dayIdx])
    val isToday = date == todayKey()
    val patientUid = bAuth.currentUser?.uid.orEmpty()
    DisposableEffect(patientUid) {
        if (patientUid.isBlank()) onDispose { }
        else {
            val registration = bDb.collection("familyProfiles").document(patientUid).collection("members")
                .addSnapshotListener { snapshot, _ ->
                    familyMembers = snapshot?.documents.orEmpty().map {
                        it.getString("name").orEmpty() to it.getString("relation").orEmpty()
                    }.filter { it.first.isNotBlank() }
                }
            onDispose { registration.remove() }
        }
    }
    val startMin = (qNum(d["startHour"]) ?: 9) * 60
    val endMin = (qNum(d["endHour"]) ?: 17) * 60
    val step = (qNum(d["slotMinutes"]) ?: 30).coerceAtLeast(10)
    val dailyCapacity = (qNum(d["dailyCapacity"]) ?: 30).coerceIn(1, 500)

    DisposableEffect(doctorId, date, patientUid) {
        var active = true
        last = 0L
        current = 0L
        queueReady = false
        queueError = ""
        val handler = Handler(Looper.getMainLooper())
        val refresh = object : Runnable {
            override fun run() {
                PushSender.queueStatus(doctorId, date) { result, error ->
                    if (active) {
                        if (result != null) {
                            last = result.optLong("last", 0L)
                            current = result.optLong("current", 0L)
                            queueReady = true
                            queueError = ""
                        } else {
                            queueReady = false
                            queueError = when (error) {
                                "DOCTOR_UNAVAILABLE" -> "الطبيبة غير معتمدة أو اشتراكها غير فعال/منتهٍ."
                                "FORBIDDEN" -> "حساب المريض غير مكتمل أو غير مخوّل."
                                "queue_patient_read_failed" -> "الخادم لا يستطيع قراءة حساب المريض من Firestore. يلزم إصلاح صلاحية حساب الخدمة."
                                "queue_doctor_read_failed" -> "الخادم لا يستطيع قراءة ملف الطبيبة من Firestore. يلزم إصلاح صلاحية حساب الخدمة."
                                "queue_subscription_read_failed" -> "الخادم لا يستطيع قراءة اشتراك الطبيبة من Firestore. يلزم إصلاح صلاحية حساب الخدمة."
                                "queue_queue_read_failed" -> "الخادم لا يستطيع قراءة سجل الطابور من Firestore. يلزم إصلاح صلاحية حساب الخدمة."
                                "queue_worker_internal_error" -> "تعذر على خادم الطابور إكمال الطلب. راجع إعدادات Firebase Worker."
                                "INVALID" , "invalid_queue_reference" -> "بيانات الطبيب أو تاريخ الحجز غير صحيحة."
                                else -> "تعذر تحميل حالة الطابور ($error). حدّث الصفحة أو تواصل مع الدعم."
                            }
                        }
                    }
                }
                if (active) handler.postDelayed(this, 15000L)
            }
        }
        refresh.run()
        onDispose {
            active = false
            handler.removeCallbacks(refresh)
        }
    }

    val (nextNo, estMin) = estimate(last, current, isToday, startMin, step)
    val full = estMin + step > endMin || nextNo > dailyCapacity

    Column(
        Modifier.fillMaxSize().background(BBg).padding(20.dp).verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        TextButton(onClick = rememberSehatiClick(onBack)) { Text("رجوع", color = BRed) }
        Text("حجز دور", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = BText)
        Text("${d["name"]} — ${d["specialty"]}", color = BRed)
        if (done) {
            Text(
                resultText, color = BGreen, fontSize = 16.sp,
                modifier = Modifier.fillMaxWidth()
                    .background(BCard, RoundedCornerShape(12.dp))
                    .border(1.dp, BGreen, RoundedCornerShape(12.dp)).padding(14.dp)
            )
            if (msg.isNotEmpty()) Text(msg, color = BDanger)
            RedButton("عرض موقع العيادة") { msg = openRoute(ctx, d) ?: "" }
            OutlinedButton(
                onClick = rememberSehatiClick(onDone), modifier = Modifier.fillMaxWidth().height(52.dp)
            ) { Text("مواعيدي", color = BText) }
        } else {
            Text("نوع الزيارة", color = BMuted, fontWeight = FontWeight.SemiBold)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                FilterChip(
                    selected = visitType == "CONSULTATION",
                    onClick = rememberSehatiClick { visitType = "CONSULTATION" },
                    label = { Text("معاينة") }
                )
                FilterChip(
                    selected = visitType == "FOLLOW_UP",
                    onClick = rememberSehatiClick { visitType = "FOLLOW_UP" },
                    label = { Text("مراجعة") }
                )
            }
            Box {
                OutlinedButton(onClick = rememberSehatiClick { familyMenu = true }, modifier = Modifier.fillMaxWidth()) {
                    Text(
                        selectedFamily?.let { "الحجز لـ: ${it.first} (${it.second})" } ?: "الحجز لي شخصياً",
                        color = BText
                    )
                }
                DropdownMenu(expanded = familyMenu, onDismissRequest = { familyMenu = false }) {
                    DropdownMenuItem(
                        text = { Text("أنا") },
                        onClick = rememberSehatiClick { selectedFamily = null; familyMenu = false }
                    )
                    familyMembers.forEach { member ->
                        DropdownMenuItem(
                            text = { Text("${member.first} — ${member.second}") },
                            onClick = rememberSehatiClick { selectedFamily = member; familyMenu = false }
                        )
                    }
                }
            }
            Text("اختر اليوم", color = BMuted)
            if (hasWorkDays(d)) Text("أيام دوام الطبيب: " + workDaysLabel(workDaysOf(d)), color = BGreen, fontSize = 13.sp)
            DayChips(days, dayIdx) { dayIdx = it }
            Column(
                Modifier.fillMaxWidth().background(BCard, RoundedCornerShape(14.dp))
                    .border(1.dp, BLine, RoundedCornerShape(14.dp)).padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Text("يحدد التطبيق وقت موعدك تلقائيًا حسب رقم دورك.", color = BMuted)
                Text("آخر رقم صدر: $last", color = BText, fontSize = 16.sp)
                if (!queueReady && queueError.isBlank()) Text("جارٍ تحميل حالة الطابور...", color = BMuted)
            if (queueError.isNotBlank()) Text(queueError, color = BDanger)
            if (full) {
                    Text(
                        if (nextNo > dailyCapacity) "اكتملت الطاقة الاستيعابية للطبيب لهذا اليوم، اختر يوماً آخر" else "الأدوار ممتلئة لهذا اليوم، اختر يومًا آخر",
                        color = BDanger, fontWeight = FontWeight.Bold
                    )
                } else {
                    Text("رقمك: $nextNo", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = BText)
                    Text(
                        "الوقت التقريبي: ${qTime(estMin)}",
                        fontSize = 18.sp, fontWeight = FontWeight.Bold, color = BGreen
                    )
                    Text("الوقت تقريبي ويتغير حسب سرعة الطبيب.", color = BMuted, fontSize = 13.sp)
                }
            }
            Field(note, { note = it }, "ملاحظة للطبيب (اختياري)")
            if (msg.isNotEmpty()) Text(msg, color = BDanger)
            RedButton("إرسال طلب الحجز", enabled = !busy && !full && queueReady) {
                busy = true
                msg = ""
                bookByQueue(
                    d, date, isToday, note.trim().take(300), visitType,
                    selectedFamily?.first.orEmpty(), selectedFamily?.second.orEmpty()
                ) { ok, text ->
                    busy = false
                    if (ok) { done = true; resultText = text } else msg = text
                }
            }
        }
    }
}
