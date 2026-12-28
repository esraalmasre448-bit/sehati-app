package com.sehati.app

import android.content.Context
import android.view.HapticFeedbackConstants
import android.view.SoundEffectConstants
import android.view.View
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private const val INTERACTION_PREFS = "sehati_interaction_preferences"
private const val SOUND_KEY = "ui_sounds_enabled"
private const val HAPTIC_KEY = "ui_haptics_enabled"

private fun interactionPrefs(context: Context) = context.applicationContext.getSharedPreferences(INTERACTION_PREFS, Context.MODE_PRIVATE)

/** Uses Android system click effects; no custom audio loop or notification channel. */
fun performUiFeedback(context: Context, view: View? = null) {
    val prefs = interactionPrefs(context)
    if (prefs.getBoolean(SOUND_KEY, true)) view?.playSoundEffect(SoundEffectConstants.CLICK)
    if (prefs.getBoolean(HAPTIC_KEY, true)) view?.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
}

@Composable
fun InteractionSettings() {
    val context = LocalContext.current
    val prefs = remember(context) { interactionPrefs(context) }
    var sounds by remember { mutableStateOf(prefs.getBoolean(SOUND_KEY, true)) }
    var haptics by remember { mutableStateOf(prefs.getBoolean(HAPTIC_KEY, true)) }
    Column(Modifier.fillMaxWidth().background(BCard, RoundedCornerShape(16.dp)).border(1.dp, BLine, RoundedCornerShape(16.dp)).padding(14.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("التفاعلات", color = BText, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("أصوات اللمس", color = BText, fontWeight = FontWeight.Medium)
                Text("صوت النقر القصير الخاص بالنظام", color = BMuted, fontSize = 11.sp)
            }
            Switch(checked = sounds, onCheckedChange = { sounds = it; prefs.edit().putBoolean(SOUND_KEY, it).apply() }, colors = SwitchDefaults.colors(checkedTrackColor = BRed))
        }
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("الاهتزاز اللمسي", color = BText, fontWeight = FontWeight.Medium)
                Text("استجابة خفيفة عند لمس عناصر التنقل", color = BMuted, fontSize = 11.sp)
            }
            Switch(checked = haptics, onCheckedChange = { haptics = it; prefs.edit().putBoolean(HAPTIC_KEY, it).apply() }, colors = SwitchDefaults.colors(checkedTrackColor = BRed))
        }
    }
}
