package com.sehati.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.compose.ui.platform.LocalLifecycleOwner
import com.google.firebase.firestore.FirebaseFirestore

/**
 * Requests workplace location access only for doctors who have configured a clinic/hospital.
 * Android remains responsible for the actual permission grant.
 */
@Composable
fun DoctorWorkplacePermissionGate(doctorUid: String) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    var hasConfiguredWorkplaces by remember(doctorUid) { mutableStateOf(false) }
    var showForegroundExplanation by remember(doctorUid) { mutableStateOf(false) }
    var showBackgroundExplanation by remember(doctorUid) { mutableStateOf(false) }

    fun foregroundGranted(): Boolean =
        context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            context.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    fun backgroundGranted(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            context.checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) == PackageManager.PERMISSION_GRANTED

    val backgroundSettings = {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", context.packageName, null)
        )
        context.startActivity(intent)
    }

    val backgroundLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted && foregroundGranted()) {
            DoctorWorkplaceGeofencing.sync(context, doctorUid)
        }
    }

    val foregroundLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestMultiplePermissions()
    ) { result ->
        val granted = result[Manifest.permission.ACCESS_FINE_LOCATION] == true ||
            result[Manifest.permission.ACCESS_COARSE_LOCATION] == true
        if (granted) {
            when {
                Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ->
                    DoctorWorkplaceGeofencing.sync(context, doctorUid)
                Build.VERSION.SDK_INT == Build.VERSION_CODES.Q ->
                    backgroundLauncher.launch(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                backgroundGranted() ->
                    DoctorWorkplaceGeofencing.sync(context, doctorUid)
                else -> showBackgroundExplanation = true
            }
        }
    }

    LaunchedEffect(doctorUid) {
        if (doctorUid.isBlank()) return@LaunchedEffect
        FirebaseFirestore.getInstance().collection("doctors").document(doctorUid).get()
            .addOnSuccessListener { snapshot ->
                val places = snapshot.get("workLocations") as? Map<*, *> ?: emptyMap<Any, Any>()
                hasConfiguredWorkplaces = listOf("clinic", "hospital").any { id ->
                    val place = places[id] as? Map<*, *> ?: return@any false
                    place["lat"] is Number && place["lng"] is Number
                }
                if (hasConfiguredWorkplaces) {
                    DoctorWorkplaceGeofencing.sync(context, doctorUid)
                    val prefs = context.getSharedPreferences(
                        "sehati_workplace_permission",
                        android.content.Context.MODE_PRIVATE
                    )
                    if (!foregroundGranted() && !prefs.getBoolean("prompted_once_$doctorUid", false)) {
                        prefs.edit().putBoolean("prompted_once_$doctorUid", true).apply()
                        showForegroundExplanation = true
                    } else if (foregroundGranted() && !backgroundGranted()) {
                        showBackgroundExplanation = true
                    }
                }
            }
    }

    DisposableEffect(lifecycleOwner, doctorUid, hasConfiguredWorkplaces) {
        if (doctorUid.isBlank() || !hasConfiguredWorkplaces) {
            onDispose { }
        } else {
            val observer = LifecycleEventObserver { _, event ->
                if (event == Lifecycle.Event.ON_RESUME) {
                    if (foregroundGranted() && backgroundGranted()) {
                        DoctorWorkplaceGeofencing.sync(context, doctorUid)
                    }
                }
            }
            lifecycleOwner.lifecycle.addObserver(observer)
            onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
        }
    }

    if (showForegroundExplanation) {
        AlertDialog(
            onDismissRequest = { showForegroundExplanation = false },
            title = { Text("تفعيل موقع العمل") },
            text = {
                Text("يحتاج Sehati إلى إذن الموقع لتحديد وجودك داخل العيادة أو المشفى المسجلين، وتحديث حالة موقع العمل تلقائياً. لا يتم تسجيل مسارك أو رفع تحركاتك المستمرة.")
            },
            confirmButton = {
                TextButton(onClick = {
                    showForegroundExplanation = false
                    foregroundLauncher.launch(
                        arrayOf(
                            Manifest.permission.ACCESS_FINE_LOCATION,
                            Manifest.permission.ACCESS_COARSE_LOCATION
                        )
                    )
                }) { Text("متابعة وطلب الإذن") }
            },
            dismissButton = {
                TextButton(onClick = { showForegroundExplanation = false }) { Text("ليس الآن") }
            }
        )
    }

    if (showBackgroundExplanation) {
        AlertDialog(
            onDismissRequest = { showBackgroundExplanation = false },
            title = { Text("السماح بالموقع طوال الوقت") },
            text = {
                Text("حتى يتمكن التطبيق من معرفة دخولك إلى العيادة أو المشفى وخروجك منه أثناء إغلاق التطبيق، فعّل إذن الموقع «السماح طوال الوقت» من إعدادات Sehati. يمكنك المتابعة دون تفعيله، لكن التحديث التلقائي لموقع العمل لن يعمل.")
            },
            confirmButton = {
                TextButton(onClick = {
                    showBackgroundExplanation = false
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        backgroundSettings()
                    } else {
                        backgroundLauncher.launch(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                    }
                }) { Text("فتح إعدادات الإذن") }
            },
            dismissButton = {
                TextButton(onClick = { showBackgroundExplanation = false }) { Text("لاحقاً") }
            }
        )
    }
}
