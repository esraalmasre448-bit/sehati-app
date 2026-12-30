package com.sehati.app

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate

data class PrescriptionMedicationDraft(
    val medicine: String,
    val dose: String,
    val times: List<String>,
    val endDate: String,
    val foodRelation: String
)

@Composable
fun PrescriptionMedicationEditor(onAdd: (PrescriptionMedicationDraft) -> Unit) {
    var medicine by remember { mutableStateOf("") }
    var dose by remember { mutableStateOf("") }
    var duration by remember { mutableStateOf("7") }
    var foodRelation by remember { mutableStateOf("AFTER") }
    var foodMenu by remember { mutableStateOf(false) }
    var times by remember { mutableStateOf(emptyList<String>()) }
    var showTimePicker by remember { mutableStateOf(false) }
    var validation by remember { mutableStateOf("") }

    val foodOptions = listOf(
        "BEFORE" to "قبل الطعام",
        "AFTER" to "بعد الطعام",
        "WITH" to "مع الطعام",
        "ANY" to "لا يرتبط بالطعام"
    )

    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text("بيانات الدواء", color = BText, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        OutlinedTextField(
            value = medicine, onValueChange = { medicine = it.take(100); validation = "" },
            modifier = Modifier.fillMaxWidth(), label = { Text("اسم الدواء") }, singleLine = true
        )
        OutlinedTextField(
            value = dose, onValueChange = { dose = it.take(80); validation = "" },
            modifier = Modifier.fillMaxWidth(), label = { Text("الجرعة") }, singleLine = true
        )
        OutlinedTextField(
            value = duration, onValueChange = { duration = it.filter(Char::isDigit).take(3); validation = "" },
            modifier = Modifier.fillMaxWidth(), label = { Text("مدة العلاج بالأيام") }, singleLine = true
        )
        Box {
            OutlinedButton(onClick = { foodMenu = true }, modifier = Modifier.fillMaxWidth()) {
                Text("علاقة الدواء بالطعام: ${foodOptions.first { it.first == foodRelation }.second}")
            }
            DropdownMenu(expanded = foodMenu, onDismissRequest = { foodMenu = false }) {
                foodOptions.forEach { option ->
                    DropdownMenuItem(
                        text = { Text(option.second) },
                        onClick = { foodRelation = option.first; foodMenu = false }
                    )
                }
            }
        }
        OutlinedButton(onClick = { showTimePicker = true }, modifier = Modifier.fillMaxWidth()) {
            Text("إضافة موعد جرعة")
        }
        if (times.isNotEmpty()) {
            Text("عدد الجرعات يومياً: ${times.size}", color = BText, fontWeight = FontWeight.SemiBold)
            times.forEach { value ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    TextButton(onClick = { times = times - value }) { Text("حذف") }
                    Text(displayMedicationTime(value), color = BText)
                }
            }
        }
        if (validation.isNotBlank()) Text(validation, color = BDanger, fontSize = 12.sp)
        Button(
            onClick = {
                val days = duration.toIntOrNull()
                when {
                    medicine.isBlank() -> validation = "اكتب اسم الدواء."
                    dose.isBlank() -> validation = "اكتب الجرعة."
                    days == null || days !in 1..365 -> validation = "مدة العلاج يجب أن تكون من يوم إلى 365 يوماً."
                    times.isEmpty() -> validation = "حدد موعد جرعة واحداً على الأقل."
                    times.size > 8 -> validation = "الحد الأقصى 8 مواعيد يومياً."
                    else -> {
                        val endDate = LocalDate.now().plusDays((days - 1).toLong()).toString()
                        onAdd(PrescriptionMedicationDraft(medicine.trim(), dose.trim(), times.sorted(), endDate, foodRelation))
                        medicine = ""; dose = ""; duration = "7"; times = emptyList(); foodRelation = "AFTER"
                        validation = ""
                    }
                }
            },
            modifier = Modifier.fillMaxWidth()
        ) { Text("إضافة الدواء إلى الوصفة") }
    }

    if (showTimePicker) {
        MedicationTimePickerDialog(
            initialTime = times.lastOrNull().orEmpty(),
            onDismiss = { showTimePicker = false },
            onConfirm = { picked ->
                if (picked in times) validation = "هذا الموعد مضاف مسبقاً."
                else if (times.size >= 8) validation = "الحد الأقصى 8 مواعيد يومياً."
                else { times = (times + picked).sorted(); validation = "" }
                showTimePicker = false
            }
        )
    }
}
