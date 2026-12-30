package com.sehati.app

import androidx.compose.foundation.background
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.window.Dialog
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlin.math.abs
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.AccessTime
import androidx.compose.material.icons.filled.Medication
import androidx.compose.material.icons.filled.NotificationsActive
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.platform.LocalContext
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.media.RingtoneManager
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.google.firebase.firestore.FieldValue

private data class MedicationPlan(
    val id: String,
    val medicine: String,
    val dose: String,
    val time: String,
    val soundUri: String,
    val endDate: String,
    val active: Boolean,
    val archived: Boolean,
    val foodRelation: String
)

private val MedBg: Color get() = BBg
private val MedSurface: Color get() = BCard
private val MedSurfaceRaised: Color get() = if (SehatiThemeState.isDark) Color(0xFF1B2029) else Color(0xFFF0F2F5)
private val MedRed: Color get() = BRed
private val MedMuted: Color get() = BMuted
private val MedLine: Color get() = BLine

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun WheelNumberColumn(
    title: String,
    values: IntRange,
    selected: Int,
    onSelected: (Int) -> Unit
) {
    val listState = rememberLazyListState(initialFirstVisibleItemIndex = selected - values.first)
    LaunchedEffect(listState) {
        snapshotFlow {
            val layout = listState.layoutInfo
            val center = (layout.viewportStartOffset + layout.viewportEndOffset) / 2
            layout.visibleItemsInfo.minByOrNull { abs(it.offset + it.size / 2 - center) }?.index
        }.distinctUntilChanged().collect { index ->
            if (index != null && index in 0 until values.count()) onSelected(values.first + index)
        }
    }
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(title, color = MedMuted, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
        Box(
            Modifier.width(82.dp).height(180.dp)
                .background(MedSurfaceRaised, RoundedCornerShape(16.dp))
                .border(1.dp, MedLine, RoundedCornerShape(16.dp))
        ) {
            Box(
                Modifier.align(Alignment.Center).fillMaxWidth().height(44.dp)
                    .padding(horizontal = 5.dp)
                    .background(MedRed.copy(alpha = 0.13f), RoundedCornerShape(10.dp))
                    .border(1.dp, MedRed.copy(alpha = 0.55f), RoundedCornerShape(10.dp))
            )
            LazyColumn(
                state = listState,
                flingBehavior = rememberSnapFlingBehavior(lazyListState = listState),
                contentPadding = PaddingValues(vertical = 68.dp),
                modifier = Modifier.fillMaxSize()
            ) {
                items(values.count()) { index ->
                    val number = values.first + index
                    Box(Modifier.fillMaxWidth().height(44.dp), contentAlignment = Alignment.Center) {
                        Text(
                            number.toString().padStart(2, '0'),
                            color = if (number == selected) BText else MedMuted.copy(alpha = 0.72f),
                            fontSize = if (number == selected) 25.sp else 20.sp,
                            fontWeight = if (number == selected) FontWeight.Bold else FontWeight.Medium
                        )
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun WheelPeriodColumn(selected: String, onSelected: (String) -> Unit) {
    val periods = listOf("صباحاً", "مساءً")
    val selectedIndex = periods.indexOf(selected).coerceAtLeast(0)
    val listState = rememberLazyListState(initialFirstVisibleItemIndex = selectedIndex)
    LaunchedEffect(listState) {
        snapshotFlow {
            val layout = listState.layoutInfo
            val center = (layout.viewportStartOffset + layout.viewportEndOffset) / 2
            layout.visibleItemsInfo.minByOrNull { abs(it.offset + it.size / 2 - center) }?.index
        }.distinctUntilChanged().collect { index ->
            if (index != null && index in periods.indices) onSelected(periods[index])
        }
    }
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text("الفترة", color = MedMuted, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
        Box(
            Modifier.width(92.dp).height(180.dp)
                .background(MedSurfaceRaised, RoundedCornerShape(16.dp))
                .border(1.dp, MedLine, RoundedCornerShape(16.dp))
        ) {
            Box(
                Modifier.align(Alignment.Center).fillMaxWidth().height(44.dp)
                    .padding(horizontal = 5.dp)
                    .background(MedRed.copy(alpha = 0.13f), RoundedCornerShape(10.dp))
                    .border(1.dp, MedRed.copy(alpha = 0.55f), RoundedCornerShape(10.dp))
            )
            LazyColumn(
                state = listState,
                flingBehavior = rememberSnapFlingBehavior(lazyListState = listState),
                contentPadding = PaddingValues(vertical = 68.dp),
                modifier = Modifier.fillMaxSize()
            ) {
                items(periods.size) { index ->
                    Box(Modifier.fillMaxWidth().height(44.dp), contentAlignment = Alignment.Center) {
                        Text(
                            periods[index],
                            color = if (periods[index] == selected) BText else MedMuted.copy(alpha = 0.72f),
                            fontSize = if (periods[index] == selected) 17.sp else 14.sp,
                            fontWeight = if (periods[index] == selected) FontWeight.Bold else FontWeight.Medium
                        )
                    }
                }
            }
        }
    }
}

private fun toDisplayHour(hour24: Int): Int = when (hour24 % 12) { 0 -> 12; else -> hour24 % 12 }
private fun toStoredHour(hour12: Int, period: String): Int =
    (hour12 % 12) + if (period == "مساءً") 12 else 0

internal fun displayMedicationTime(value: String): String {
    val parts = value.split(":")
    val hour = parts.getOrNull(0)?.toIntOrNull() ?: return value
    val minute = parts.getOrNull(1)?.toIntOrNull() ?: return value
    if (hour !in 0..23 || minute !in 0..59) return value
    return "%02d:%02d %s".format(toDisplayHour(hour), minute, if (hour < 12) "صباحاً" else "مساءً")
}

@Composable
internal fun MedicationTimePickerDialog(
    initialTime: String,
    onDismiss: () -> Unit,
    onConfirm: (String) -> Unit
) {
    val parts = initialTime.split(":")
    val initialHour24 = parts.getOrNull(0)?.toIntOrNull()?.coerceIn(0, 23) ?: 8
    var hour by remember(initialTime) { mutableIntStateOf(toDisplayHour(initialHour24)) }
    var minute by remember(initialTime) { mutableIntStateOf(parts.getOrNull(1)?.toIntOrNull()?.coerceIn(0, 59) ?: 0) }
    var period by remember(initialTime) { mutableStateOf(if (initialHour24 < 12) "صباحاً" else "مساءً") }
    Dialog(onDismissRequest = onDismiss) {
        Surface(
            shape = RoundedCornerShape(24.dp),
            color = MedSurface,
            tonalElevation = 8.dp,
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(
                Modifier.padding(20.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                Text("اختيار وقت التذكير", color = BText, fontSize = 18.sp, fontWeight = FontWeight.Bold)
                Text(
                    "%02d:%02d %s".format(hour, minute, period),
                    color = MedRed,
                    fontSize = 25.sp,
                    fontWeight = FontWeight.Bold
                )
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    WheelNumberColumn("الساعة", 1..12, hour) { hour = it }
                    Text(":", color = BText, fontSize = 28.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 5.dp))
                    WheelNumberColumn("الدقائق", 0..59, minute) { minute = it }
                    Spacer(Modifier.width(5.dp))
                    WheelPeriodColumn(period) { period = it }
                }
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    TextButton(onClick = onDismiss, modifier = Modifier.weight(1f)) {
                        Text("إلغاء", color = MedMuted)
                    }
                    Button(
                        onClick = { onConfirm("%02d:%02d".format(toStoredHour(hour, period), minute)) },
                        modifier = Modifier.weight(1f),
                        colors = ButtonDefaults.buttonColors(containerColor = MedRed)
                    ) {
                        Text("تأكيد", color = Color.White, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }
}

@Composable
fun MedicationPlansScreen(onBack: () -> Unit) {
    val uid = bAuth.currentUser?.uid.orEmpty()
    val ctx = LocalContext.current
    var exactAlarmAllowed by remember(ctx) { mutableStateOf(MedicationReminderScheduler.canScheduleExactAlarms(ctx)) }
    val exactAlarmSettingsLauncher = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        exactAlarmAllowed = MedicationReminderScheduler.canScheduleExactAlarms(ctx)
        if (exactAlarmAllowed) MedicationReminderScheduler.restore(ctx)
    }
    var medicine by remember { mutableStateOf("") }
    var dose by remember { mutableStateOf("") }
    var time by remember { mutableStateOf("") }
    var showTimePicker by remember { mutableStateOf(false) }
    var editingTime by remember { mutableStateOf<String?>(null) }
    var endDate by remember { mutableStateOf("") }
    var soundUri by remember { mutableStateOf("") }
    var soundName by remember { mutableStateOf("نغمة الهاتف الافتراضية") }
    val ringtonePicker = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        if (result.resultCode == android.app.Activity.RESULT_OK) {
            val picked = result.data?.getParcelableExtra<android.net.Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            soundUri = picked?.toString().orEmpty()
            soundName = picked?.let { RingtoneManager.getRingtone(ctx, it)?.getTitle(ctx) } ?: "صامت"
        }
    }
    var plans by remember { mutableStateOf<List<MedicationPlan>>(emptyList()) }
    var loaded by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var info by remember { mutableStateOf("") }
    var showArchived by remember { mutableStateOf(false) }

    DisposableEffect(uid) {
        if (uid.isBlank()) {
            loaded = true
            onDispose { }
        } else {
            val registration = bDb.collection("medicationReminders").document(uid)
                .collection("items").addSnapshotListener { snapshot, exception ->
                    if (exception != null) {
                        error = when ((exception as? com.google.firebase.firestore.FirebaseFirestoreException)?.code) {
                            com.google.firebase.firestore.FirebaseFirestoreException.Code.PERMISSION_DENIED ->
                                "لا توجد صلاحية لقراءة جدول الأدوية."
                            else -> "تعذر تحميل جدول الأدوية. حاول مجدداً."
                        }
                    } else {
                        plans = snapshot?.documents.orEmpty().map { doc ->
                            MedicationPlan(
                                id = doc.id,
                                medicine = doc.getString("medicine").orEmpty(),
                                dose = doc.getString("dose").orEmpty(),
                                time = ((doc.get("times") as? List<*>)?.filterIsInstance<String>())?.takeIf { it.isNotEmpty() }?.joinToString(", ") ?: doc.getString("time").orEmpty(),
                                soundUri = doc.getString("soundUri").orEmpty(),
                                endDate = doc.getString("endDate").orEmpty(),
                                active = doc.getBoolean("active") == true,
                                archived = doc.getBoolean("archived") == true,
                                foodRelation = doc.getString("foodRelation").orEmpty()
                            )
                        }.sortedWith(compareBy<MedicationPlan> { !it.active }.thenBy { it.time })
                        plans.forEach { plan ->
                            val expired = plan.endDate.isNotBlank() && MedicationReminderScheduler.isPastEndDate(plan.endDate)
                            if (expired && !plan.archived) {
                                bDb.collection("medicationReminders").document(uid).collection("items")
                                    .document(plan.id).update(mapOf("active" to false, "archived" to true, "archivedAt" to FieldValue.serverTimestamp(), "updatedAt" to FieldValue.serverTimestamp()))
                                MedicationReminderScheduler.cancel(ctx, "$uid:${plan.id}")
                            } else if (plan.active) MedicationReminderScheduler.schedule(ctx, "$uid:${plan.id}", plan.medicine, plan.dose, plan.time.split(",").map { it.trim() }, plan.soundUri, plan.endDate)
                            else MedicationReminderScheduler.cancel(ctx, "$uid:${plan.id}")
                        }
                        error = ""
                    }
                    loaded = true
                }
            val prescriptionRegistration = bDb.collection("prescriptions")
                .whereEqualTo("patientId", uid)
                .addSnapshotListener { snapshot, exception ->
                    if (exception == null) {
                        val prescriptions = snapshot?.documents?.map { it.data.orEmpty() + ("id" to it.id) }.orEmpty()
                        syncPrescriptionMedications(ctx, uid, prescriptions)
                    }
                }
            onDispose {
                registration.remove()
                prescriptionRegistration.remove()
            }
        }
    }

    val fieldColors = OutlinedTextFieldDefaults.colors(
        focusedTextColor = BText,
        unfocusedTextColor = BText,
        focusedBorderColor = MedRed,
        unfocusedBorderColor = MedLine,
        focusedLabelColor = Color(0xFFFF6B72),
        unfocusedLabelColor = MedMuted,
        cursorColor = MedRed,
        focusedContainerColor = MedSurfaceRaised,
        unfocusedContainerColor = MedSurfaceRaised
    )

    Column(
        Modifier.fillMaxSize().background(MedBg).verticalScroll(rememberScrollState()).padding(horizontal = 18.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            IconButton(onClick = rememberSehatiClick(onBack)) {
                Icon(Icons.Filled.ArrowBack, contentDescription = "رجوع", tint = BText)
            }
            Column(horizontalAlignment = Alignment.End) {
                Text("الرعاية اليومية", color = MedMuted, fontSize = 11.sp)
                Text("جدول أدويتي", color = BText, fontSize = 23.sp, fontWeight = FontWeight.Bold)
            }
            Box(
                Modifier.size(44.dp).background(MedRed.copy(alpha = 0.14f), CircleShape)
                    .border(1.dp, MedRed.copy(alpha = 0.35f), CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.Medication, null, tint = BRed, modifier = Modifier.size(24.dp))
            }
        }

        Row(
            Modifier.fillMaxWidth().background(
                androidx.compose.ui.graphics.Brush.linearGradient(if (SehatiThemeState.isDark) listOf(Color(0xFF20232B), Color(0xFF14171D)) else listOf(Color(0xFFFFFFFF), Color(0xFFF0F2F5))),
                RoundedCornerShape(20.dp)
            ).border(1.dp, MedLine, RoundedCornerShape(20.dp)).padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Box(
                Modifier.size(46.dp).background(MedRed.copy(alpha = 0.16f), CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.NotificationsActive, null, tint = BRed, modifier = Modifier.size(24.dp))
            }
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.End) {
                Text("لا تنسَ جرعتك", color = BText, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                Text(
                    "نظّم مواعيد أدويتك وحدد نهاية العلاج لإيقاف التذكيرات تلقائياً.",
                    color = MedMuted, fontSize = 12.sp, textAlign = TextAlign.End, lineHeight = 18.sp
                )
            }
        }

        Column(
            Modifier.fillMaxWidth().background(MedSurface, RoundedCornerShape(22.dp))
                .border(1.dp, MedLine, RoundedCornerShape(22.dp)).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.End) {
                Text("إضافة دواء جديد", color = BText, fontSize = 17.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.width(8.dp))
                Icon(Icons.Filled.Add, null, tint = MedRed)
            }
            OutlinedTextField(
                value = medicine, onValueChange = { medicine = it; error = ""; info = "" },
                modifier = Modifier.fillMaxWidth(), label = { Text("اسم الدواء") },
                placeholder = { Text("مثال: سيتامول", color = MedMuted.copy(alpha = 0.7f)) },
                singleLine = true, enabled = !busy, shape = RoundedCornerShape(14.dp), colors = fieldColors
            )
            OutlinedTextField(
                value = dose, onValueChange = { dose = it; error = ""; info = "" },
                modifier = Modifier.fillMaxWidth(), label = { Text("الجرعة") },
                placeholder = { Text("مثال: حبة واحدة بعد الطعام", color = MedMuted.copy(alpha = 0.7f)) },
                singleLine = true, enabled = !busy, shape = RoundedCornerShape(14.dp), colors = fieldColors
            )
            OutlinedTextField(
                value = endDate, onValueChange = { endDate = it; error = ""; info = "" },
                modifier = Modifier.fillMaxWidth(), label = { Text("تاريخ انتهاء العلاج (اختياري)") },
                placeholder = { Text("2026-12-20", color = MedMuted.copy(alpha = 0.7f)) },
                singleLine = true, enabled = !busy, shape = RoundedCornerShape(14.dp), colors = fieldColors
            )
            OutlinedButton(
                onClick = { editingTime = null; showTimePicker = true; error = ""; info = "" },
                modifier = Modifier.fillMaxWidth().height(58.dp),
                enabled = !busy,
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = BText)
            ) {
                Icon(Icons.Filled.AccessTime, null, tint = MedRed)
                Spacer(Modifier.width(10.dp))
                Text(if (time.isBlank()) "اختيار وقت التذكير" else "إضافة وقت تذكير آخر", fontWeight = FontWeight.SemiBold)
            }
            if (time.isNotBlank()) {
                Row(
                    Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    time.split(",").map { it.trim() }.filter { it.isNotBlank() }.forEach { selectedTime ->
                        Surface(
                            color = MedRed.copy(alpha = 0.12f),
                            shape = RoundedCornerShape(12.dp),
                            border = androidx.compose.foundation.BorderStroke(1.dp, MedRed.copy(alpha = 0.35f))
                        ) {
                            Row(
                                Modifier.padding(start = 12.dp, end = 4.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(displayMedicationTime(selectedTime), color = BText, fontWeight = FontWeight.Bold, modifier = Modifier.clickable { editingTime = selectedTime; showTimePicker = true }.padding(vertical = 9.dp))
                                IconButton(
                                    onClick = {
                                        time = time.split(",").map { it.trim() }.filter { it.isNotBlank() && it != selectedTime }.joinToString(", ")
                                    },
                                    enabled = !busy,
                                    modifier = Modifier.size(32.dp)
                                ) {
                                    Text("×", color = MedRed, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                }
            }
            Row(
                Modifier.fillMaxWidth().background(MedSurfaceRaised, RoundedCornerShape(12.dp)).padding(12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.End
            ) {
                Text("لفّ عجلات الساعة والدقائق لاختيار موعد كل جرعة. تتكرر يومياً.", color = MedMuted, fontSize = 12.sp)
                Spacer(Modifier.width(8.dp))
                Icon(Icons.Filled.Schedule, null, tint = Color(0xFFFF6971), modifier = Modifier.size(18.dp))
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !exactAlarmAllowed) {
                Column(
                    Modifier.fillMaxWidth().background(MedSurfaceRaised, RoundedCornerShape(14.dp))
                        .border(1.dp, MedRed.copy(alpha = 0.45f), RoundedCornerShape(14.dp)).padding(12.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp), horizontalAlignment = Alignment.End
                ) {
                    Text("لزيادة دقة مواعيد الأدوية", color = BText, fontWeight = FontWeight.Bold)
                    Text("التذكيرات محفوظة على الجهاز، لكنها قد تتأخر حالياً بسبب عدم تفعيل إذن المنبّهات الدقيقة. فعّل الإذن من إعدادات Android لتحسين الالتزام بالوقت المحدد.", color = MedMuted, fontSize = 12.sp)
                    OutlinedButton(onClick = rememberSehatiClick {
                        val request = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${ctx.packageName}"))
                        runCatching { exactAlarmSettingsLauncher.launch(request) }.onFailure {
                            exactAlarmSettingsLauncher.launch(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${ctx.packageName}")))
                        }
                    }) { Text("تفعيل دقة التذكيرات") }
                }
            }
            OutlinedButton(onClick = rememberSehatiClick { ringtonePicker.launch(Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply { putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION); putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "اختيار نغمة تذكير الدواء"); putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, soundUri.takeIf { it.isNotBlank() }?.let(android.net.Uri::parse)); putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, true); putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true) }) }, modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(14.dp)) { Text("نغمة التذكير: $soundName") }
            Button(
                onClick = rememberSehatiClick { val m = medicine.trim()
                    val d = dose.trim()
                    val times = time.split(",").map { it.trim() }.filter { it.isNotBlank() }
                    if (uid.isBlank()) {
                        error = "سجّل الدخول أولاً لحفظ جدول أدويتك."
                    } else if (m.isBlank() || d.isBlank() || times.isEmpty()) {
                        error = "اكتب اسم الدواء والجرعة ووقتاً واحداً على الأقل."
                    } else {
                        val parsedEndDate = endDate.trim().takeIf { it.isNotBlank() }?.let { raw ->
                            runCatching { java.time.LocalDate.parse(raw) }.getOrNull()
                                ?: runCatching {
                                    java.time.LocalDate.parse(
                                        raw,
                                        java.time.format.DateTimeFormatter.ofPattern("d/M/uuuu", java.util.Locale.US)
                                    )
                                }.getOrNull()
                        }
                        val normalizedEndDate = parsedEndDate?.toString().orEmpty()
                        when {
                            endDate.isNotBlank() && (parsedEndDate == null || parsedEndDate.isBefore(java.time.LocalDate.now())) ->
                                error = "تحقق من تاريخ انتهاء العلاج. أدخله بصيغة يوم/شهر/سنة مثل 1/1/2027، ويجب ألا يكون بالماضي."
                            m.length > 100 || d.length > 80 ->
                                error = "اسم الدواء أو الجرعة أطول من الحد المسموح."
                            times.any { !Regex("^([01]\\d|2[0-3]):[0-5]\\d$").matches(it) } ->
                                error = "تعذر قراءة أحد أوقات الجرعات. أعد اختيار الوقت من عجلات الساعة والدقائق."
                            times.distinct().size != times.size ->
                                error = "لا يمكن إضافة الوقت نفسه أكثر من مرة."
                            else -> {
                                busy = true
                        error = ""
                        info = ""
                        val ref = bDb.collection("medicationReminders").document(uid)
                            .collection("items").document()
                        ref.set(
                            mapOf(
                                "medicine" to m,
                                "dose" to d,
                                "time" to times.first(),
                                "times" to times,
                                "soundUri" to soundUri,
                                "endDate" to normalizedEndDate,
                                "foodRelation" to "ANY",
                                "archived" to false,
                                "active" to true,
                                "createdAt" to FieldValue.serverTimestamp(),
                                "updatedAt" to FieldValue.serverTimestamp()
                            )
                        ).addOnSuccessListener {
                            MedicationReminderScheduler.schedule(ctx, "$uid:${ref.id}", m, d, times, soundUri, normalizedEndDate)
                            medicine = ""; dose = ""; time = ""; endDate = ""
                            exactAlarmAllowed = MedicationReminderScheduler.canScheduleExactAlarms(ctx)
                            info = if (exactAlarmAllowed) "تمت إضافة الدواء وتفعيل التذكير اليومي الدقيق على هذا الجهاز." else "تم حفظ الدواء وجدولة تنبيه محلي. فعّل إذن المنبّهات الدقيقة لتحسين دقة الموعد."
                            busy = false
                        }.addOnFailureListener {
                            error = if (it is com.google.firebase.firestore.FirebaseFirestoreException &&
                                it.code == com.google.firebase.firestore.FirebaseFirestoreException.Code.PERMISSION_DENIED
                            ) "رفضت قواعد Firestore حفظ البيانات. لم يُحفظ الدواء."
                            else "تعذر حفظ الدواء. حاول مرة أخرى."
                            busy = false
                        }
                            }
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth().height(54.dp),
                enabled = !busy,
                shape = RoundedCornerShape(16.dp),
                colors = ButtonDefaults.buttonColors(containerColor = MedRed, contentColor = Color.White)
            ) {
                if (busy) CircularProgressIndicator(Modifier.size(20.dp), color = BText, strokeWidth = 2.dp)
                else {
                    Icon(Icons.Filled.Add, null, modifier = Modifier.size(19.dp))
                    Spacer(Modifier.width(8.dp))
                    Text("إضافة إلى جدول الأدوية", fontWeight = FontWeight.Bold, fontSize = 15.sp)
                }
            }
        }

        if (showTimePicker) {
            MedicationTimePickerDialog(
                initialTime = editingTime ?: time.split(",").map { it.trim() }.lastOrNull().orEmpty(),
                onDismiss = { showTimePicker = false; editingTime = null },
                onConfirm = { picked ->
                    val existing = time.split(",").map { it.trim() }.filter { it.isNotBlank() && it != editingTime }
                    if (picked in existing) error = "هذا الوقت مضاف مسبقاً."
                    else { time = (existing + picked).distinct().sorted().joinToString(", "); error = ""; info = "" }
                    editingTime = null
                    showTimePicker = false
                }
            )
        }

        if (error.isNotBlank()) {
            Text(error, color = BRed, fontSize = 13.sp, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.End)
        }
        if (info.isNotBlank()) {
            Text(info, color = Color(0xFF43D6A4), fontSize = 13.sp, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.End)
        }

        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
            Surface(color = MedSurfaceRaised, shape = RoundedCornerShape(20.dp)) {
                Text("${plans.count { if (showArchived) it.archived else !it.archived }} دواء", color = MedMuted, fontSize = 11.sp, modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp))
            }
            Text(if (showArchived) "أرشيف الأدوية" else "أدويتك النشطة", color = BText, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedButton(onClick = rememberSehatiClick { showArchived = true }, modifier = Modifier.weight(1f), colors = ButtonDefaults.outlinedButtonColors(contentColor = if (showArchived) MedRed else MedMuted)) { Text("الأرشيف") }
            Button(onClick = rememberSehatiClick { showArchived = false }, modifier = Modifier.weight(1f), colors = ButtonDefaults.buttonColors(containerColor = if (!showArchived) MedRed else MedSurfaceRaised, contentColor = if (!showArchived) Color.White else MedMuted)) { Text("الأدوية النشطة") }
        }
        val visiblePlans = plans.filter { it.archived == showArchived }
        when {
            !loaded -> Box(Modifier.fillMaxWidth().padding(24.dp), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = MedRed)
            }
            visiblePlans.isEmpty() -> Column(
                Modifier.fillMaxWidth().background(MedSurface, RoundedCornerShape(18.dp)).padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Icon(Icons.Filled.Medication, null, tint = MedMuted, modifier = Modifier.size(34.dp))
                Text("لا توجد أدوية مسجلة بعد", color = BText, fontWeight = FontWeight.SemiBold)
                Text("أضف أول دواء لتبدأ بتنظيم مواعيدك.", color = MedMuted, fontSize = 12.sp)
            }
            else -> visiblePlans.forEach { plan ->
                Row(
                    Modifier.fillMaxWidth().background(MedSurface, RoundedCornerShape(18.dp))
                        .border(1.dp, MedLine, RoundedCornerShape(18.dp)).padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    if (!plan.archived) Switch(
                        checked = plan.active,
                        onCheckedChange = rememberSehatiToggle { active ->
                            bDb.collection("medicationReminders").document(uid).collection("items")
                                .document(plan.id)
                                .update(mapOf("active" to active, "updatedAt" to FieldValue.serverTimestamp()))
                                .addOnSuccessListener {
                                    if (active) MedicationReminderScheduler.schedule(ctx, "$uid:${plan.id}", plan.medicine, plan.dose, plan.time.split(",").map { it.trim() }, plan.soundUri, plan.endDate)
                                    else MedicationReminderScheduler.cancel(ctx, "$uid:${plan.id}")
                                }
                                .addOnFailureListener { error = "تعذر تحديث حالة الدواء. لم تتغير البيانات." }
                        },
                        colors = SwitchDefaults.colors(checkedThumbColor = Color.White, checkedTrackColor = MedRed)
                    )
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(plan.medicine, color = BText, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                        Text("الجرعة: ${plan.dose}", color = MedMuted, fontSize = 12.sp)
                        Text("مواعيد الجرعات: ${plan.time.split(",").joinToString("، ") { displayMedicationTime(it.trim()) }}", color = if (SehatiThemeState.isDark) Color(0xFFFF747B) else BRed, fontSize = 12.sp)
                        if (plan.endDate.isNotBlank()) Text("ينتهي العلاج: ${plan.endDate}", color = MedMuted, fontSize = 11.sp)
                        val foodLabel = when (plan.foodRelation) { "BEFORE" -> "قبل الطعام"; "AFTER" -> "بعد الطعام"; "WITH" -> "مع الطعام"; "ANY" -> "لا يرتبط بالطعام"; else -> "" }
                        if (foodLabel.isNotBlank()) Text("علاقة الطعام: $foodLabel", color = MedMuted, fontSize = 11.sp)
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(plan.time.split(",").joinToString("، ") { displayMedicationTime(it.trim()) }, color = if (SehatiThemeState.isDark) Color(0xFFFF747B) else BRed, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                            Spacer(Modifier.width(5.dp))
                            Icon(Icons.Filled.Schedule, null, tint = MedMuted, modifier = Modifier.size(15.dp))
                        }
                        Text(if (plan.archived) "منتهي ومحفوظ في الأرشيف" else if (plan.active) "التذكير مفعّل" else "التذكير متوقف", color = if (plan.active && !plan.archived) Color(0xFF43D6A4) else MedMuted, fontSize = 11.sp)
                    }
                    Box(
                        Modifier.size(44.dp).background(MedRed.copy(alpha = 0.13f), RoundedCornerShape(14.dp)),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Filled.Medication, null, tint = Color(0xFFFF6971), modifier = Modifier.size(25.dp))
                    }
                }
            }
        }
        val doseHistory = remember { ctx.getSharedPreferences("medication_dose_log", android.content.Context.MODE_PRIVATE).all.entries.sortedByDescending { it.key.toLongOrNull() ?: 0L }.take(8) }
        Column(
            Modifier.fillMaxWidth().background(MedSurface, RoundedCornerShape(18.dp))
                .border(1.dp, MedLine, RoundedCornerShape(18.dp)).padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Text("سجل الجرعات الأخيرة", color = BText, fontWeight = FontWeight.Bold, fontSize = 16.sp, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.End)
            if (doseHistory.isEmpty()) {
                Text("سيظهر هنا ما تؤكده أو تؤجله من إشعارات الدواء.", color = MedMuted, fontSize = 12.sp, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.End)
            } else {
                doseHistory.forEach { entry ->
                    Text(entry.value?.toString()?.replace("|", " • ").orEmpty(), color = MedMuted, fontSize = 12.sp, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.End)
                }
            }
        }
        Spacer(Modifier.height(12.dp))
    }
}
