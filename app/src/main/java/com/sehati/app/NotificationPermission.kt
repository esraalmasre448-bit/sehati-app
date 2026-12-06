package com.sehati.app

import android.Manifest
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext

/**
 * إعداد قناة الإشعارات وطلب إذن Android 13+ مرة واحدة عند تشغيل التطبيق.
 * رفض الإذن لا يمنع استخدام التطبيق؛ يمكن تفعيله لاحقاً من إعدادات النظام.
 */
object NotificationPermission {
    private const val CHANNEL_ID = "sehati_general"
    private const val PREFS = "sehati_notification_permission"
    private const val REQUESTED_KEY = "requested_once"
    private const val REQUEST_CODE = 7301

    fun createChannel(activity: Activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = activity.getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return

        val channel = NotificationChannel(
            CHANNEL_ID,
            "إشعارات الطريق الصحي",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "تنبيهات المواعيد والدور والرسائل والوصفات الطبية"
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 350, 180, 350)
            setShowBadge(true)
            setSound(
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
        }
        manager.createNotificationChannel(channel)
    }
}


/** Shows a short explanation first; the user then decides whether Android should show its permission dialog. */
@Composable
fun NotificationPermissionPrompt(enabled: Boolean) {
    val context = LocalContext.current
    val activity = context as? Activity
    var showExplanation by remember { mutableStateOf(false) }

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { /* Android stores the user's decision; the app remains usable either way. */ }

    LaunchedEffect(enabled, activity) {
        if (!enabled || activity == null) return@LaunchedEffect
        NotificationPermission.createChannel(activity)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return@LaunchedEffect
        val granted = activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        val prefs = activity.getSharedPreferences("sehati_notification_permission", Activity.MODE_PRIVATE)
        if (!granted && !prefs.getBoolean("requested_once", false)) {
            showExplanation = true
        }
    }

    if (showExplanation && activity != null) {
        AlertDialog(
            onDismissRequest = {
                activity.getSharedPreferences("sehati_notification_permission", Activity.MODE_PRIVATE)
                    .edit().putBoolean("requested_once", true).apply()
                showExplanation = false
            },
            title = { Text("تفعيل الإشعارات") },
            text = {
                Text("حتى تصلك تنبيهات تأكيد المواعيد وتغيّر الدور والرسائل والوصفات الطبية، يحتاج Sehati إلى إذن إرسال الإشعارات. يمكنك رفض الإذن ومتابعة استخدام التطبيق.")
            },
            confirmButton = {
                TextButton(onClick = {
                    activity.getSharedPreferences("sehati_notification_permission", Activity.MODE_PRIVATE)
                        .edit().putBoolean("requested_once", true).apply()
                    showExplanation = false
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        permissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                    }
                }) { Text("متابعة وطلب الإذن") }
            },
            dismissButton = {
                TextButton(onClick = {
                    activity.getSharedPreferences("sehati_notification_permission", Activity.MODE_PRIVATE)
                        .edit().putBoolean("requested_once", true).apply()
                    showExplanation = false
                }) { Text("ليس الآن") }
            }
        )
    }
}
