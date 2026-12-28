package com.sehati.app

import android.content.Context
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.DarkMode
import androidx.compose.material.icons.filled.LightMode
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Persisted app-wide appearance preference. */
object SehatiThemeState {
    var isDark by mutableStateOf(true)
        private set

    fun initialize(context: Context) {
        isDark = context.applicationContext
            .getSharedPreferences("sehati_appearance", Context.MODE_PRIVATE)
            .getBoolean("dark_mode", true)
    }

    fun setDark(context: Context, dark: Boolean) {
        isDark = dark
        context.applicationContext
            .getSharedPreferences("sehati_appearance", Context.MODE_PRIVATE)
            .edit()
            .putBoolean("dark_mode", dark)
            .apply()
    }
}

@Composable
fun AppearanceSetting() {
    val context = androidx.compose.ui.platform.LocalContext.current
    val dark = SehatiThemeState.isDark
    Row(
        Modifier.fillMaxWidth()
            .background(BCard, RoundedCornerShape(16.dp))
            .border(1.dp, BLine, RoundedCornerShape(16.dp))
            .padding(horizontal = 14.dp, vertical = 13.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Icon(
            if (dark) Icons.Filled.DarkMode else Icons.Filled.LightMode,
            contentDescription = null,
            tint = BRed
        )
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text("مظهر التطبيق", color = BText, fontWeight = FontWeight.Bold, fontSize = 14.sp)
            Text(
                if (dark) "الوضع الداكن مفعّل" else "الوضع الفاتح مفعّل",
                color = BMuted,
                fontSize = 12.sp
            )
        }
        Switch(
            checked = dark,
            onCheckedChange = rememberSehatiToggle { SehatiThemeState.setDark(context, it) },
            colors = SwitchDefaults.colors(
                checkedThumbColor = Color.White,
                checkedTrackColor = BRed,
                uncheckedThumbColor = Color.White,
                uncheckedTrackColor = Color(0xFF8A929E)
            )
        )
    }
}
