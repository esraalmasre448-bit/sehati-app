package com.sehati.app

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowBack
import androidx.compose.material.icons.filled.FamilyRestroom
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.google.firebase.firestore.FieldValue

private data class FamilyMember(val id: String, val name: String, val relation: String)

@Composable
fun FamilyProfilesScreen(onBack: () -> Unit) {
    val uid = bAuth.currentUser?.uid.orEmpty()
    var name by remember { mutableStateOf("") }
    var relation by remember { mutableStateOf("") }
    var members by remember { mutableStateOf<List<FamilyMember>>(emptyList()) }
    var loaded by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var info by remember { mutableStateOf("") }

    DisposableEffect(uid) {
        if (uid.isBlank()) {
            loaded = true
            onDispose { }
        } else {
            val registration = bDb.collection("familyProfiles").document(uid).collection("members")
                .addSnapshotListener { snapshot, exception ->
                    if (exception != null) error = "تعذر تحميل أفراد العائلة."
                    else {
                        members = snapshot?.documents.orEmpty().map {
                            FamilyMember(it.id, it.getString("name").orEmpty(), it.getString("relation").orEmpty())
                        }.sortedBy { it.name }
                        error = ""
                    }
                    loaded = true
                }
            onDispose { registration.remove() }
        }
    }

    Column(
        Modifier.fillMaxSize().background(BBg).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = rememberSehatiClick(onBack)) {
                Icon(Icons.Filled.ArrowBack, "رجوع", tint = BText)
            }
            Icon(Icons.Filled.FamilyRestroom, null, tint = BRed)
            Spacer(Modifier.width(8.dp))
            Text("ملفات العائلة", color = BText, fontSize = 21.sp, fontWeight = FontWeight.Bold)
        }

        Text(
            "أضف أسماء أفراد عائلتك لتختار الشخص عند طلب موعد. الحجز يبقى تحت حسابك، ويظهر للطبيب اسم الشخص الذي اخترته.",
            color = BMuted, fontSize = 13.sp
        )

        Column(
            Modifier.fillMaxWidth().background(BCard, RoundedCornerShape(16.dp))
                .border(1.dp, BLine, RoundedCornerShape(16.dp)).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            OutlinedTextField(
                value = name, onValueChange = { name = it.take(100); error = ""; info = "" },
                modifier = Modifier.fillMaxWidth(), label = { Text("اسم فرد العائلة") },
                singleLine = true, enabled = !busy
            )
            OutlinedTextField(
                value = relation, onValueChange = { relation = it.take(40); error = ""; info = "" },
                modifier = Modifier.fillMaxWidth(), label = { Text("صلة القرابة (مثال: الأم)") },
                singleLine = true, enabled = !busy
            )
            Button(
                onClick = rememberSehatiClick {
                    val n = name.trim()
                    val r = relation.trim()
                    if (n.isBlank() || r.isBlank()) error = "اكتب الاسم وصلة القرابة."
                    else {
                        busy = true
                        error = ""
                        info = ""
                        bDb.collection("familyProfiles").document(uid).collection("members").document()
                            .set(mapOf(
                                "name" to n,
                                "relation" to r,
                                "createdAt" to FieldValue.serverTimestamp()
                            )).addOnSuccessListener {
                                name = ""
                                relation = ""
                                busy = false
                                info = "تمت إضافة فرد العائلة."
                            }.addOnFailureListener {
                                busy = false
                                error = "لم يتم الحفظ. تحقق من صلاحيات Firestore."
                            }
                    }
                },
                enabled = !busy && uid.isNotBlank(),
                modifier = Modifier.fillMaxWidth().height(48.dp)
            ) {
                if (busy) CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
                else Text("إضافة فرد العائلة")
            }
        }

        if (error.isNotBlank()) Text(error, color = BDanger, fontSize = 13.sp)
        if (info.isNotBlank()) Text(info, color = BGreen, fontSize = 13.sp)

        Text("الأفراد المسجلون", color = BText, fontSize = 17.sp, fontWeight = FontWeight.Bold)

        when {
            !loaded -> Box(
                Modifier.fillMaxWidth().padding(24.dp),
                contentAlignment = Alignment.Center
            ) {
                CircularProgressIndicator(color = BRed)
            }
            members.isEmpty() -> Text("لم تضف أفراداً بعد.", color = BMuted, fontSize = 13.sp)
            else -> LazyColumn(
                Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(12.dp),
                contentPadding = PaddingValues(bottom = 16.dp)
            ) {
                items(members, key = { it.id }) { member ->
                    Row(
                        Modifier.fillMaxWidth().background(BCard, RoundedCornerShape(16.dp))
                            .border(1.dp, BLine, RoundedCornerShape(16.dp)).padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(member.name, color = BText, fontWeight = FontWeight.Bold)
                            Text(member.relation, color = BMuted, fontSize = 12.sp)
                        }
                        TextButton(
                            onClick = rememberSehatiClick {
                                bDb.collection("familyProfiles").document(uid).collection("members")
                                    .document(member.id).delete()
                                    .addOnFailureListener { error = "تعذر حذف الملف." }
                            }
                        ) {
                            Text("حذف", color = BDanger)
                        }
                    }
                }
            }
        }
    }
}
