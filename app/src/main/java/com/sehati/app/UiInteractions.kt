package com.sehati.app

import android.content.Context
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
import android.view.HapticFeedbackConstants
import android.view.View
import androidx.compose.foundation.background
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.ui.composed
import androidx.compose.ui.draw.scale
import androidx.compose.ui.platform.LocalView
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

/**
 * Shared tactile card interaction: restrained press scale, native ripple,
 * and the user's persisted sound/haptic preferences.
 */
fun Modifier.sehatiInteractive(enabled: Boolean = true, onClick: () -> Unit): Modifier = composed {
    val context = LocalContext.current
    val view = LocalView.current
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val scale = animateFloatAsState(
        targetValue = if (pressed) 0.975f else 1f,
        animationSpec = tween(120, easing = FastOutSlowInEasing),
        label = "sehati-card-press"
    )
    this
        .scale(scale.value)
        .clickable(
            enabled = enabled,
            interactionSource = source,
            indication = LocalIndication.current
        ) {
            performUiFeedback(context, view)
            onClick()
        }
}

/**
 * Plays a short app-owned UI confirmation tone instead of relying on the
 * device's optional system-click sound setting.
 */
private fun playUiClickTone() {
    val tone = try {
        ToneGenerator(AudioManager.STREAM_MUSIC, 55)
    } catch (_: RuntimeException) {
        return
    }
    val started = try {
        tone.startTone(ToneGenerator.TONE_PROP_BEEP, 55)
    } catch (_: RuntimeException) {
        false
    }
    if (started) {
        Handler(Looper.getMainLooper()).postDelayed({
            try { tone.release() } catch (_: RuntimeException) { }
        }, 120L)
    } else {
        try { tone.release() } catch (_: RuntimeException) { }
    }
}

/** Plays the app UI tone and/or haptic feedback according to saved preferences. */
fun performUiFeedback(context: Context, view: View? = null) {
    val prefs = interactionPrefs(context)
    if (prefs.getBoolean(SOUND_KEY, true)) playUiClickTone()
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
            Switch(checked = sounds, onCheckedChange = rememberSehatiToggle { sounds = it; prefs.edit().putBoolean(SOUND_KEY, it).apply() }, colors = SwitchDefaults.colors(checkedTrackColor = BRed))
        }
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("الاهتزاز اللمسي", color = BText, fontWeight = FontWeight.Medium)
                Text("استجابة خفيفة عند لمس عناصر التنقل", color = BMuted, fontSize = 11.sp)
            }
            Switch(checked = haptics, onCheckedChange = rememberSehatiToggle { haptics = it; prefs.edit().putBoolean(HAPTIC_KEY, it).apply() }, colors = SwitchDefaults.colors(checkedTrackColor = BRed))
        }
    }
}

/** Wraps Material control callbacks with the persisted system sound and haptic preferences. */
@Composable
fun rememberSehatiClick(onClick: () -> Unit): () -> Unit {
    val context = LocalContext.current
    val view = LocalView.current
    val latestClick by rememberUpdatedState(onClick)
    return remember(context, view) {
        { performUiFeedback(context, view); latestClick() }
    }
}

/** Adds the same preference-aware feedback to discrete toggle controls. */
@Composable
fun rememberSehatiToggle(onChange: (Boolean) -> Unit): (Boolean) -> Unit {
    val context = LocalContext.current
    val view = LocalView.current
    val latestChange by rememberUpdatedState(onChange)
    return remember(context, view) {
        { checked: Boolean -> performUiFeedback(context, view); latestChange(checked) }
    }
}
