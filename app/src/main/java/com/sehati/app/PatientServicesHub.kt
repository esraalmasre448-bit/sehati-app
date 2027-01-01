package com.sehati.app

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private data class PatientServiceItem(
    val title: String,
    val subtitle: String,
    val icon: ImageVector,
    val destination: String
)

private data class PatientServiceGroup(
    val title: String,
    val items: List<PatientServiceItem>
)

/** مركز موحد يطابق مرجع طريق صحتي ويحافظ على وجهات الخدمات الحالية. */
@Composable
fun PatientServicesHub(onBack: () -> Unit, onNavigate: (String) -> Unit) {
    val groups = listOf(
        PatientServiceGroup(
            "الحجز والرعاية",
            listOf(
                PatientServiceItem("البحث عن طبيب", "ابحث حسب التخصص والمدينة", Icons.Filled.Search, "search"),
                PatientServiceItem("المواعيد", "حجوزاتك ومواعيدك القادمة", Icons.Filled.CalendarMonth, "myappts"),
                PatientServiceItem("الانتظار في العيادة", "تابع رقمك والدور الحالي", Icons.Filled.Groups, "queue"),
                PatientServiceItem("مواقع العيادات", "اعثر على موقع العيادة", Icons.Filled.LocationOn, "route")
            )
        ),
        PatientServiceGroup(
            "ملفي الصحي",
            listOf(
                PatientServiceItem("ملفي الصحي", "معلوماتك الصحية الأساسية", Icons.Filled.HealthAndSafety, "health_profile"),
                PatientServiceItem("الوصفات الطبية", "الوصفات المسجلة لك", Icons.Filled.Description, "patient_prescriptions")
            )
        ),
        PatientServiceGroup(
            "التواصل والخدمات",
            listOf(
                PatientServiceItem("تذكير الأدوية", "مواعيد وجرعات أدويتك", Icons.Filled.Medication, "medication_plans"),
                PatientServiceItem("أفراد العائلة", "ملفات أفراد عائلتك", Icons.Filled.FamilyRestroom, "family_profiles"),
                PatientServiceItem("المفضلة", "الأطباء الذين حفظتهم", Icons.Filled.Favorite, "favorites"),
                PatientServiceItem("الرسائل", "محادثاتك مع الأطباء", Icons.Filled.Chat, "messages")
            )
        )
    )

    Column(
        Modifier.fillMaxSize()
            .background(BBg)
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 48.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            IconButton(
                onClick = rememberSehatiClick(onBack),
                modifier = Modifier.size(48.dp)
            ) {
                Icon(Icons.Filled.ArrowForward, contentDescription = "رجوع", tint = BText)
            }
            Text(
                "مركز الخدمات الصحية",
                color = BText,
                fontSize = 22.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.weight(1f)
            )
        }

        groups.forEach { group ->
            Column(
                Modifier.fillMaxWidth()
                    .background(BCard, RoundedCornerShape(20.dp))
                    .border(1.dp, BLine, RoundedCornerShape(20.dp))
                    .padding(12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Row(
                    Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Box(
                        Modifier.width(4.dp).height(20.dp)
                            .background(BRed, RoundedCornerShape(2.dp))
                    )
                    Text(
                        group.title,
                        color = BText,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
                group.items.chunked(2).forEach { rowItems ->
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        rowItems.forEach { item ->
                            PatientServiceCard(item, Modifier.weight(1f)) {
                                onNavigate(item.destination)
                            }
                        }
                        if (rowItems.size == 1) Spacer(Modifier.weight(1f))
                    }
                }
            }
        }
    }
}

@Composable
private fun PatientServiceCard(
    item: PatientServiceItem,
    modifier: Modifier,
    onClick: () -> Unit
) {
    Column(
        modifier
            .heightIn(min = 112.dp)
            .background(BBg, RoundedCornerShape(16.dp))
            .border(1.dp, BLine, RoundedCornerShape(16.dp))
            .sehatiInteractive { onClick() }
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Box(
            Modifier.size(40.dp)
                .background(BCard, CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                item.icon,
                contentDescription = item.title,
                tint = BMuted,
                modifier = Modifier.size(22.dp)
            )
        }
        Text(
            item.title,
            color = BText,
            fontWeight = FontWeight.Bold,
            fontSize = 14.sp
        )
        Text(
            item.subtitle,
            color = BMuted,
            fontSize = 12.sp,
            lineHeight = 16.sp
        )
    }
}
