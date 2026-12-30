package com.sehati.app

import android.content.Context
import com.google.firebase.firestore.FieldValue
import java.time.LocalDate

fun syncPrescriptionMedications(
    context: Context,
    patientUid: String,
    prescriptions: List<Map<String, Any?>>
) {
    if (patientUid.isBlank()) return
    prescriptions.filter {
        it["kind"] == "rx" && it["status"] != "VOIDED" &&
            (it["structuredMedicationCount"] as? Number)?.toInt()?.let { count -> count > 0 } == true
    }.forEach { prescription ->
        val prescriptionId = prescription["id"]?.toString().orEmpty()
        val doctorId = prescription["doctorId"]?.toString().orEmpty()
        if (prescriptionId.isBlank() || doctorId.isBlank()) return@forEach
        bDb.collection("prescriptions").document(prescriptionId).collection("medications")
            .get().addOnSuccessListener { medicationSnapshot ->
                medicationSnapshot.documents.forEach medicationLoop@ { medication ->
                    val medicine = medication.getString("medicine").orEmpty()
                    val dose = medication.getString("dose").orEmpty()
                    val times = (medication.get("times") as? List<*>)?.filterIsInstance<String>().orEmpty()
                    val endDate = medication.getString("endDate").orEmpty()
                    val foodRelation = medication.getString("foodRelation").orEmpty()
                    if (medicine.isBlank() || dose.isBlank() || times.isEmpty() || times.size > 8 ||
                        !times.all { Regex("^([01]\\d|2[0-3]):[0-5]\\d$").matches(it) } ||
                        runCatching { LocalDate.parse(endDate) }.isFailure ||
                        foodRelation !in listOf("BEFORE", "AFTER", "WITH", "ANY") || times.distinct().size != times.size) return@medicationLoop

                    val itemId = "rx_${prescriptionId}_${medication.id}"
                    val itemRef = bDb.collection("medicationReminders").document(patientUid)
                        .collection("items").document(itemId)
                    itemRef.get().addOnSuccessListener { existing ->
                        if (!existing.exists()) {
                            val itemData = hashMapOf<String, Any>(
                                "medicine" to medicine,
                                "dose" to dose,
                                "time" to times.first(),
                                "times" to times,
                                "soundUri" to "",
                                "endDate" to endDate,
                                "archived" to false,
                                "active" to true,
                                "prescriptionId" to prescriptionId,
                                "prescriptionMedicationId" to medication.id,
                                "prescribedByDoctorId" to doctorId,
                                "foodRelation" to foodRelation,
                                "createdAt" to FieldValue.serverTimestamp(),
                                "updatedAt" to FieldValue.serverTimestamp()
                            )
                            itemRef.set(itemData).addOnSuccessListener {
                                MedicationReminderScheduler.schedule(
                                    context, "$patientUid:$itemId", medicine, dose, times, "", endDate
                                )
                            }
                        }
                    }
                }
            }
    }
}
