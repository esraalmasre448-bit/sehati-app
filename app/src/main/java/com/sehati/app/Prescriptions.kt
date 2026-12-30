package com.sehati.app

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.Save
import androidx.compose.material.icons.filled.Mic
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import android.content.Intent
import android.speech.RecognizerIntent
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import com.google.firebase.firestore.FieldValue

@Composable
fun DoctorPrescriptionsScreen(onBack: () -> Unit) {
    val uid = bAuth.currentUser?.uid.orEmpty()
    var doctorName by remember { mutableStateOf("") }
    var appointments by remember { mutableStateOf<List<Map<String, Any?>>>(emptyList()) }
    var selected by remember { mutableStateOf<Map<String, Any?>?>(null) }
    var kind by remember { mutableStateOf("rx") }
    var body by remember { mutableStateOf("") }
    var status by remember { mutableStateOf("") }
    var saving by remember { mutableStateOf(false) }
    var confirmSend by remember { mutableStateOf(false) }
    var structuredMeds by remember { mutableStateOf<List<PrescriptionMedicationDraft>>(emptyList()) }
    var showMedicationEditor by remember { mutableStateOf(false) }
    val voiceInput = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        if (result.resultCode == android.app.Activity.RESULT_OK) {
            val spoken = result.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull().orEmpty()
            if (spoken.isNotBlank()) body = listOf(body.trim(), spoken).filter { it.isNotBlank() }.joinToString("\n")
        }
    }

    LaunchedEffect(uid) {
        if (uid.isNotBlank()) {
            bDb.collection("doctors").document(uid).get()
                .addOnSuccessListener { doctorName = it.getString("name").orEmpty() }
        }
    }
    DisposableEffect(uid) {
        val reg = bDb.collection("appointments").whereEqualTo("doctorId", uid).limit(300)
            .addSnapshotListener { snap, error ->
                if (error != null) {
                    status = "تعذر تحميل المواعيد. تحقق من الاتصال."
                } else {
                    appointments = snap?.documents?.map { it.data.orEmpty() + ("id" to it.id) }
                        ?.filter { it["status"] == "CONFIRMED" || it["status"] == "DONE" }
                        ?.sortedByDescending { it["date"].toString() }.orEmpty()
                }
            }
        onDispose { reg.remove() }
    }

    Column(
        Modifier.fillMaxSize().background(BBg).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = rememberSehatiClick(onBack)) {
                Icon(Icons.Filled.ArrowBack, "رجوع", tint = BText)
            }
            Text("الوصفات الطبية", color = BText, fontSize = 22.sp, fontWeight = FontWeight.Bold)
        }
        Text("اكتب وصفة أو طلب تحليل واربطه بموعد المريض.", color = BMuted, fontSize = 13.sp)
        if (appointments.isEmpty()) {
            Text("لا توجد مواعيد مؤكدة أو مكتملة لربط وصفة بها.", color = BMuted)
        } else {
            Text("اختر المريض والموعد", color = BText, fontWeight = FontWeight.Bold)
            LazyColumn(
                Modifier.weight(1f, fill = false).heightIn(max = 220.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                items(appointments, key = { it["id"].toString() }) { appointment ->
                    val active = selected?.get("id") == appointment["id"]
                    Column(
                        Modifier.fillMaxWidth()
                            .background(if (active) BRed.copy(alpha = 0.16f) else BCard, RoundedCornerShape(12.dp))
                            .border(1.dp, if (active) BRed else BLine, RoundedCornerShape(12.dp))
                            .sehatiInteractive {
                                if (selected?.get("id") != appointment["id"]) {
                                    selected = appointment
                                    body = ""
                                    structuredMeds = emptyList()
                                    status = ""
                                }
                            }
                            .padding(12.dp)
                    ) {
                        Text(appointment["patientName"]?.toString().orEmpty().ifBlank { "مريض" },
                            color = BText, fontWeight = FontWeight.Bold)
                        Text("${appointment["date"] ?: ""} • ${appointment["time"] ?: ""}",
                            color = BMuted, fontSize = 12.sp)
                    }
                }
            }
        }
        Text("نوع المستند", color = BText, fontWeight = FontWeight.Bold)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilterChip(selected = kind == "rx", onClick = rememberSehatiClick { kind = "rx" }, label = { Text("وصفة دوائية") })
            FilterChip(selected = kind == "lab", onClick = rememberSehatiClick { kind = "lab"; structuredMeds = emptyList() }, label = { Text("طلب تحاليل") })
        }
        if (kind == "rx") {
            OutlinedButton(
                onClick = rememberSehatiClick {
                    if (structuredMeds.size < 8) showMedicationEditor = true
                    else status = "الحد الأقصى 8 أدوية في الوصفة الواحدة."
                },
                modifier = Modifier.fillMaxWidth(),
                enabled = structuredMeds.size < 8
            ) {
                Text(if (structuredMeds.size < 8) "إضافة دواء بجرعات ومواعيد منظمة" else "اكتمل الحد الأقصى للأدوية")
            }
            structuredMeds.forEachIndexed { index, med ->
                Column(Modifier.fillMaxWidth().background(BCard, RoundedCornerShape(10.dp)).padding(10.dp)) {
                    Text(med.medicine, color = BText, fontWeight = FontWeight.Bold)
                    Text("الجرعة: ${med.dose} • ${med.times.size} مرات يومياً", color = BMuted, fontSize = 12.sp)
                    Text("المواعيد: ${med.times.joinToString("، ") { displayMedicationTime(it) }}", color = BMuted, fontSize = 12.sp)
                    Text("ينتهي: ${med.endDate} • ${when (med.foodRelation) { "BEFORE" -> "قبل الطعام"; "AFTER" -> "بعد الطعام"; "WITH" -> "مع الطعام"; else -> "لا يرتبط بالطعام" }}", color = BMuted, fontSize = 12.sp)
                    TextButton(onClick = rememberSehatiClick { structuredMeds = structuredMeds.filterIndexed { i, _ -> i != index } }) { Text("إزالة الدواء") }
                }
            }
        }
        if (showMedicationEditor) {
            Dialog(onDismissRequest = { showMedicationEditor = false }) {
                Surface(color = BCard, shape = RoundedCornerShape(18.dp), modifier = Modifier.fillMaxWidth().heightIn(max = 650.dp)) {
                    Column {
                        PrescriptionMedicationEditor { med -> structuredMeds = structuredMeds + med; showMedicationEditor = false }
                        TextButton(onClick = { showMedicationEditor = false }, modifier = Modifier.fillMaxWidth()) { Text("إغلاق") }
                    }
                }
            }
        }
        OutlinedTextField(
            value = body, onValueChange = { if (it.length <= 2000) body = it },
            modifier = Modifier.fillMaxWidth().heightIn(min = 150.dp),
            label = { Text(if (kind == "rx") "ملاحظات وتعليمات إضافية (اختياري)" else "اكتب التحاليل المطلوبة") },
            placeholder = { Text(if (kind == "rx") "أضف أي تعليمات عامة للوصفة..." else "اكتب تفاصيل التحاليل المطلوبة...") },
            minLines = 5, maxLines = 8,
            colors = OutlinedTextFieldDefaults.colors(
                focusedTextColor = BText, unfocusedTextColor = BText,
                focusedBorderColor = BRed, unfocusedBorderColor = BLine,
                focusedLabelColor = BRed, unfocusedLabelColor = BMuted,
                cursorColor = BRed
            )
        )
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedButton(
                onClick = rememberSehatiClick { val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar")
                        putExtra(RecognizerIntent.EXTRA_PROMPT, "أملِ نص الوصفة ثم راجعه قبل الإرسال")
                    }
                    runCatching { voiceInput.launch(intent) }.onFailure { status = "الإملاء الصوتي غير متاح على هذا الجهاز." }
                }, modifier = Modifier.weight(1f)
            ) { Icon(Icons.Filled.Mic, null); Spacer(Modifier.width(6.dp)); Text("إملاء صوتي") }
            Text("${body.length}/2000", color = BMuted, fontSize = 11.sp, modifier = Modifier.align(Alignment.CenterVertically))
        }
        if (status.isNotBlank()) Text(status, color = if (status.startsWith("تم")) BGreen else BDanger)
        Button(
            onClick = rememberSehatiClick { val appointment = selected ?: return@rememberSehatiClick
                if (body.isBlank() && (kind != "rx" || structuredMeds.isEmpty())) { status = "اكتب تفاصيل المستند أو أضف دواءً منظماً."; return@rememberSehatiClick }
                confirmSend = true
            },
            enabled = !saving && selected != null && (body.isNotBlank() || (kind == "rx" && structuredMeds.isNotEmpty())),
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = BRed, contentColor = Color.White)
        ) {
            Icon(Icons.Filled.Save, null)
            Spacer(Modifier.width(8.dp))
            Text("مراجعة واعتماد وإرسال")
        }
        if (confirmSend) {
            AlertDialog(
                onDismissRequest = { if (!saving) confirmSend = false },
                title = { Text("اعتماد الوصفة قبل الإرسال") },
                text = { Text("راجع اسم المريض والوصفة والأدوية والجرعات والمواعيد ومدة العلاج قبل الإرسال. لن تُضاف الأدوية إلى جدول المريض إلا من البيانات التي اعتمدتها.") },
                confirmButton = {
                    TextButton(onClick = rememberSehatiClick { val appointment = selected ?: return@rememberSehatiClick
                        confirmSend = false
                        saving = true
                status = ""
                val patientId = appointment["patientId"]?.toString().orEmpty()
                val data = hashMapOf<String, Any>(
                    "doctorId" to uid,
                    "doctorName" to doctorName,
                    "patientId" to patientId,
                    "patientName" to appointment["patientName"]?.toString().orEmpty(),
                    "appointmentId" to appointment["id"]?.toString().orEmpty(),
                    "kind" to kind,
                    "text" to body.trim().ifBlank { "وصفة دوائية منظمة" },
                    "structuredMedicationCount" to structuredMeds.size,
                    "createdAt" to FieldValue.serverTimestamp()
                )
                        val prescriptionRef = bDb.collection("prescriptions").document()
                        val batch = bDb.batch()
                        batch.set(prescriptionRef, data)
                        structuredMeds.forEach { med ->
                            val medicationRef = prescriptionRef.collection("medications").document()
                            batch.set(medicationRef, mapOf(
                                "medicine" to med.medicine,
                                "dose" to med.dose,
                                "times" to med.times,
                                "endDate" to med.endDate,
                                "foodRelation" to med.foodRelation,
                                "createdAt" to FieldValue.serverTimestamp()
                            ))
                        }
                        batch.commit()
                            .addOnSuccessListener {
                                val sentMedicationCount = structuredMeds.size
                                body = ""
                                structuredMeds = emptyList()
                                status = if (sentMedicationCount > 0) "تم إرسال الوصفة مع $sentMedicationCount دواءً منظماً للمريض." else "تم اعتماد المستند وإرساله للمريض."
                                saving = false
                            }
                            .addOnFailureListener {
                                status = "تعذر حفظ الوصفة أو الأدوية. لم يكتمل الإرسال. تحقق من الصلاحيات والاتصال."
                                saving = false
                            }
                    }, enabled = !saving) { Text(if (saving) "جارٍ الإرسال…" else "اعتماد وإرسال") }
                },
                dismissButton = { TextButton(onClick = rememberSehatiClick { confirmSend = false }) { Text("رجوع للمراجعة") } }
            )
        }
    }
}
