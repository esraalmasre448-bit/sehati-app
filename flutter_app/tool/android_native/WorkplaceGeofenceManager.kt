package com.sehati.app

import android.Manifest
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Android-owned background workplace geofences.
 * Only workplace identifiers/status are sent; raw device coordinates are never uploaded.
 */
internal object WorkplaceGeofenceManager {
    private const val PREFS = "sehati_workplace_geofence_state"
    private const val KEY_WORKPLACES = "workplaces"
    private const val KEY_ACTIVE = "active_workplaces"
    private const val REQUEST_CODE = 7315
    private val executor = Executors.newSingleThreadExecutor()

    fun sync(context: Context, args: Map<*, *>, onComplete: (Boolean) -> Unit) {
        val access = args["accessToken"] as? String ?: throw IllegalArgumentException("Missing access token")
        val refresh = args["refreshToken"] as? String ?: throw IllegalArgumentException("Missing refresh token")
        val baseUrl = args["baseUrl"] as? String ?: throw IllegalArgumentException("Missing API URL")
        val rows = args["workplaces"] as? List<*> ?: emptyList<Any>()
        WorkplaceGeofenceAuthStore.save(context, access, refresh, baseUrl)
        val valid = JSONArray()
        rows.filterIsInstance<Map<*, *>>().forEach { row ->
            val id = row["id"]?.toString().orEmpty()
            val lat = (row["latitude"] as? Number)?.toDouble()
            val lng = (row["longitude"] as? Number)?.toDouble()
            val radius = (row["radiusMeters"] as? Number)?.toFloat() ?: 180f
            val enabled = row["isEnabled"] != false
            if (id.isNotBlank() && lat != null && lng != null &&
                lat in -90.0..90.0 && lng in -180.0..180.0 &&
                radius in 50f..1000f && enabled
            ) {
                valid.put(JSONObject().put("id", id).put("latitude", lat)
                    .put("longitude", lng).put("radiusMeters", radius))
            }
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY_WORKPLACES, valid.toString())
            .putStringSet(KEY_ACTIVE, mutableSetOf())
            .commit()
        executor.execute {
            var sessionValid = false
            try {
                val auth = WorkplaceGeofenceAuthStore.read(context)
                if (auth != null) {
                    postPresence(context, auth.baseUrl, auth.accessToken, auth.refreshToken,
                        JSONObject().put("status", "OFFSITE").put("workplaceId", JSONObject.NULL))
                    sessionValid = WorkplaceGeofenceAuthStore.read(context) != null
                }
            } finally {
                Handler(Looper.getMainLooper()).post {
                    if (sessionValid) register(context, valid, onComplete)
                    else {
                        clear(context)
                        onComplete(false)
                    }
                }
            }
        }
    }

    fun updateCredentials(context: Context, args: Map<*, *>) {
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!preferences.contains(KEY_WORKPLACES) || WorkplaceGeofenceAuthStore.read(context) == null) return
        val access = args["accessToken"] as? String ?: return
        val refresh = args["refreshToken"] as? String ?: return
        val baseUrl = args["baseUrl"] as? String ?: return
        WorkplaceGeofenceAuthStore.save(context, access, refresh, baseUrl)
    }

    fun clear(context: Context) {
        try {
            LocationServices.getGeofencingClient(context).removeGeofences(pendingIntent(context))
        } catch (_: Exception) { }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().commit()
        WorkplaceGeofenceAuthStore.clear(context)
    }

    private fun hasBackgroundPermission(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            context.checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) == PackageManager.PERMISSION_GRANTED

    private fun register(context: Context, rows: JSONArray, onComplete: (Boolean) -> Unit = {}) {
        if (!hasBackgroundPermission(context) ||
            (context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED &&
             context.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) != PackageManager.PERMISSION_GRANTED)
        ) {
            onComplete(false)
            return
        }
        val geofences = ArrayList<Geofence>()
        for (i in 0 until rows.length()) {
            val row = rows.optJSONObject(i) ?: continue
            geofences += Geofence.Builder()
                .setRequestId(row.getString("id"))
                .setCircularRegion(row.getDouble("latitude"), row.getDouble("longitude"), row.getDouble("radiusMeters").toFloat())
                .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_ENTER or Geofence.GEOFENCE_TRANSITION_EXIT)
                .setLoiteringDelay(60_000)
                .setNotificationResponsiveness(30_000)
                .setExpirationDuration(Geofence.NEVER_EXPIRE)
                .build()
        }
        val client = LocationServices.getGeofencingClient(context)
        val pending = pendingIntent(context)
        if (geofences.isEmpty()) {
            client.removeGeofences(pending).addOnCompleteListener { onComplete(false) }
            return
        }
        val request = GeofencingRequest.Builder()
            .setInitialTrigger(GeofencingRequest.INITIAL_TRIGGER_ENTER)
            .addGeofences(geofences)
            .build()
        client.removeGeofences(pending)
            .addOnSuccessListener {
                client.addGeofences(request, pending)
                    .addOnSuccessListener { onComplete(true) }
                    .addOnFailureListener { onComplete(false) }
            }
            .addOnFailureListener { onComplete(false) }
    }

    private fun pendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, WorkplaceGeofenceReceiver::class.java)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        return PendingIntent.getBroadcast(context, REQUEST_CODE, intent, flags)
    }

    fun restore(context: Context, onComplete: () -> Unit = {}) {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_WORKPLACES, null)
        val rows = try { JSONArray(raw ?: "[]") } catch (_: Exception) { JSONArray() }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putStringSet(KEY_ACTIVE, emptySet()).commit()
        executor.execute {
            val auth = WorkplaceGeofenceAuthStore.read(context)
            if (auth == null) {
                Handler(Looper.getMainLooper()).post {
                    clear(context)
                    onComplete()
                }
                return@execute
            }
            var sessionValid = false
            try {
                postPresence(context, auth.baseUrl, auth.accessToken, auth.refreshToken,
                    JSONObject().put("status", "OFFSITE").put("workplaceId", JSONObject.NULL))
                sessionValid = WorkplaceGeofenceAuthStore.read(context) != null
            } finally {
                Handler(Looper.getMainLooper()).post {
                    if (sessionValid) register(context, rows) { onComplete() }
                    else {
                        clear(context)
                        onComplete()
                    }
                }
            }
        }
    }

    fun handleTransition(context: Context, intent: Intent, onComplete: () -> Unit = {}) {
        val event = GeofencingEvent.fromIntent(intent)
        if (event == null || event.hasError()) {
            onComplete()
            return
        }
        val transition = event.geofenceTransition
        if (transition != Geofence.GEOFENCE_TRANSITION_ENTER &&
            transition != Geofence.GEOFENCE_TRANSITION_EXIT
        ) {
            onComplete()
            return
        }
        val ids = event.triggeringGeofences.orEmpty().map { it.requestId }.distinct()
        if (ids.isEmpty()) {
            onComplete()
            return
        }
        executor.execute {
          try {
            val auth = WorkplaceGeofenceAuthStore.read(context) ?: return@execute
            val stored = try {
                JSONArray(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_WORKPLACES, "[]"))
            } catch (_: Exception) { JSONArray() }
            val known = (0 until stored.length()).mapNotNull { stored.optJSONObject(it)?.optString("id") }.toSet()
            val matching = ids.filter { known.contains(it) }
            if (matching.isEmpty()) return@execute
            val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val active = preferences.getStringSet(KEY_ACTIVE, mutableSetOf()).orEmpty().toMutableSet()
            if (transition == Geofence.GEOFENCE_TRANSITION_ENTER) active.addAll(matching)
            else active.removeAll(matching.toSet())
            preferences.edit().putStringSet(KEY_ACTIVE, active).commit()
            val stillAtWork = active.firstOrNull { known.contains(it) }
            val body = if (stillAtWork != null) {
                JSONObject().put("status", "AT_WORK").put("workplaceId", stillAtWork)
            } else {
                JSONObject().put("status", "OFFSITE").put("workplaceId", JSONObject.NULL)
            }
            postPresence(context, auth.baseUrl, auth.accessToken, auth.refreshToken, body)
          } finally { onComplete() }
        }
    }

    private fun postPresence(context: Context, baseUrl: String, access: String, refresh: String, body: JSONObject) {
        var token = access
        try {
            var response = request(baseUrl, "/api/v1/doctor/workplace-presence", "POST", token, body.toString())
            if (response.first == 401) {
                val rotated = request(baseUrl, "/api/v1/auth/refresh", "POST", null,
                    JSONObject().put("refreshToken", refresh).toString())
                if (rotated.first !in 200..299) {
                    clear(context)
                    return
                }
                val data = JSONObject(rotated.second)
                val newAccess = data.optString("accessToken")
                val newRefresh = data.optString("refreshToken")
                if (newAccess.isBlank() || newRefresh.isBlank()) {
                    clear(context)
                    return
                }
                token = newAccess
                // Persist rotated credentials using the existing Keystore-backed store.
                WorkplaceGeofenceAuthStore.save(context, newAccess, newRefresh, baseUrl)
                response = request(baseUrl, "/api/v1/doctor/workplace-presence", "POST", token, body.toString())
            }
            if (response.first == 401) WorkplaceGeofenceAuthStore.clear(context)
        } catch (_: Exception) { }
    }

    private fun request(baseUrl: String, path: String, method: String, token: String?, body: String): Pair<Int, String> {
        val connection = URL(baseUrl.trimEnd('/') + path).openConnection() as HttpURLConnection
        return try {
            connection.requestMethod = method
            connection.connectTimeout = 4_000
            connection.readTimeout = 4_000
            connection.setRequestProperty("Accept", "application/json")
            connection.setRequestProperty("Content-Type", "application/json; charset=utf-8")
            if (!token.isNullOrBlank()) connection.setRequestProperty("Authorization", "Bearer $token")
            connection.doOutput = true
            connection.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            val text = stream?.bufferedReader()?.use { it.readText() }.orEmpty()
            code to text
        } finally { connection.disconnect() }
    }
}

internal class WorkplaceGeofenceReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        WorkplaceGeofenceManager.handleTransition(context.applicationContext, intent) { pending.finish() }
    }
}

internal class WorkplaceGeofenceBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return
        val pending = goAsync()
        WorkplaceGeofenceManager.restore(context.applicationContext) { pending.finish() }
    }
}
