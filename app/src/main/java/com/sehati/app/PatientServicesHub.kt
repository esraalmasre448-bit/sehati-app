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
import androidx.compose.ui.graphics.Color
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

/** مركز موحد يربط المريض بالخدمات الموجودة فعلياً داخل التطبيق. */
@Composable
fun PatientServicesHub(onBack: () -> Unit, onNavigate: (String) -> Unit) {
    val groups = listOf(
        "الحجز والرعاية" to listOf(
            PatientServiceItem("ابحث عن طبيب", "حسب التخصص والمدينة", Icons.Filled.Search, "search"),
            PatientServiceItem("مواعيدي", "الحجوزات وحالات الموافقة", Icons.Filled.CalendarMonth, "myappts"),
            PatientServiceItem("الدور والانتظار", "تابع رقمك والدور الحالي", Icons.Filled.Groups, "queue"),
            PatientServiceItem("اتجاهات العيادة", "الوصول إلى موقع الطبيب", Icons.Filled.Directions, "route")
        ),
        "ملفي الصحي" to listOf(
            PatientServiceItem("ملفي الصحي", "معلوماتك الصحية الأساسية", Icons.Filled.HealthAndSafety, "health_profile"),
            PatientServiceItem("وصفاتي الطبية", "الوصفات المسجلة لك", Icons.Filled.Description, "patient_prescriptions"),
            PatientServiceItem("جدول أدويتي", "خطط وتذكيرات الأدوية", Icons.Filled.Medication, "medication_plans"),
            PatientServiceItem("ملفات العائلة", "إدارة ملفات أفراد العائلة", Icons.Filled.FamilyRestroom, "family_profiles")
        ),
        "التواصل والخدمات" to listOf(
            PatientServiceItem("أطبائي المفضلون", "الوصول السريع لأطبائك", Icons.Filled.Favorite, "favorites"),
            PatientServiceItem("الرسائل", "محادثاتك مع الأطباء", Icons.Filled.Chat, "messages"),
            PatientServiceItem("الطوارئ", "معلومات وجهات الطوارئ", Icons.Filled.Warning, "emergency")
        )
    )

    Column(
        Modifier.fillMaxSize()
            .background(BBg)
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp)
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
            Box(
                Modifier.size(44.dp)
                    .background(BRed.copy(alpha = 0.10f), CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    Icons.Filled.HealthAndSafety,
                    contentDescription = null,
                    tint = BRed,
                    modifier = Modifier.size(24.dp)
                )
            }
        }

        groups.forEach { (heading, items) ->
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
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
                        heading,
                        color = BText,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
                items.chunked(2).forEach { rowItems ->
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
    val iconTint = if (item.destination == "emergency") BRed else BMuted
    Column(
        modifier
            .heightIn(min = 132.dp)
            .background(BCard, RoundedCornerShape(16.dp))
            .border(1.dp, BLine, RoundedCornerShape(16.dp))
            .sehatiInteractive { onClick() }
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Box(
            Modifier.size(40.dp)
                .background(BBg, CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                item.icon,
                contentDescription = item.title,
                tint = iconTint,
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
