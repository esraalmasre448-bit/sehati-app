package com.sehati.app

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.runtime.Composable

/** Shared visual header for the refreshed patient, doctor and developer screens. */
@Composable
fun SehatiHero(
    eyebrow: String,
    title: String,
    subtitle: String,
    icon: ImageVector,
    modifier: Modifier = Modifier
) {
    Row(
        modifier.fillMaxWidth()
            .background(
                Brush.linearGradient(
                    listOf(if (SehatiThemeState.isDark) Color(0xFF1B2029) else Color(0xFFFFFFFF), if (SehatiThemeState.isDark) Color(0xFF10141D) else Color(0xFFF0F2F5), if (SehatiThemeState.isDark) Color(0xFF301419) else Color(0xFFFFF0F1))
                ),
                RoundedCornerShape(22.dp)
            )
            .border(1.dp, if (SehatiThemeState.isDark) Color(0xFF30343D) else BLine, RoundedCornerShape(22.dp))
            .padding(horizontal = 16.dp, vertical = 17.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(13.dp)
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
            Text(eyebrow, color = if (SehatiThemeState.isDark) Color(0xFFFF7278) else BRed, fontSize = 11.sp, fontWeight = FontWeight.Bold)
            Text(title, color = BText, fontSize = 20.sp, fontWeight = FontWeight.Bold)
            Text(subtitle, color = BMuted, fontSize = 12.sp, lineHeight = 18.sp)
        }
        Box(
            Modifier.size(54.dp).background(Color(0x33E5171F), CircleShape)
                .border(1.dp, Color(0x88E94B55), CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Icon(icon, contentDescription = null, tint = if (SehatiThemeState.isDark) Color.White else BRed, modifier = Modifier.size(28.dp))
        }
    }
}
