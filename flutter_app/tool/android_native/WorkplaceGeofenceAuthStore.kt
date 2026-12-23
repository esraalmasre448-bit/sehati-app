package com.sehati.app

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal data class WorkplaceGeofenceAuth(
    val accessToken: String,
    val refreshToken: String,
    val baseUrl: String
)

/** Stores the limited background-geofence API credentials encrypted with Android Keystore. */
internal object WorkplaceGeofenceAuthStore {
    private const val PREFS = "sehati_workplace_geofence_auth"
    private const val ALIAS = "sehati_workplace_geofence_auth_v1"
    private const val ACCESS = "access"
    private const val REFRESH = "refresh"
    private const val BASE_URL = "base_url"

    @Synchronized
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(ALIAS, null) as? SecretKey
        if (existing != null) return existing
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .setKeySize(256)
                .build()
        )
        return generator.generateKey()
    }

    private fun encrypt(value: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(cipher.iv + encrypted, Base64.NO_WRAP)
    }

    private fun decrypt(value: String): String {
        val bytes = Base64.decode(value, Base64.NO_WRAP)
        require(bytes.size > 12) { "Invalid encrypted workplace credential" }
        val iv = bytes.copyOfRange(0, 12)
        val encrypted = bytes.copyOfRange(12, bytes.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, iv))
        return String(cipher.doFinal(encrypted), Charsets.UTF_8)
    }

    fun save(context: Context, accessToken: String, refreshToken: String, baseUrl: String) {
        require(accessToken.isNotBlank() && refreshToken.isNotBlank()) { "Missing session credentials" }
        val uri = android.net.Uri.parse(baseUrl.trim())
        require(uri.host != null && (uri.scheme == "https" ||
            (uri.scheme == "http" && uri.host in setOf("localhost", "127.0.0.1", "10.0.2.2")))) {
            "The API URL is not permitted for background geofencing"
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(ACCESS, encrypt(accessToken))
            .putString(REFRESH, encrypt(refreshToken))
            .putString(BASE_URL, baseUrl.trim().trimEnd('/'))
            .commit()
    }

    fun read(context: Context): WorkplaceGeofenceAuth? {
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val access = preferences.getString(ACCESS, null) ?: return null
        val refresh = preferences.getString(REFRESH, null) ?: return null
        val baseUrl = preferences.getString(BASE_URL, null) ?: return null
        return try {
            WorkplaceGeofenceAuth(decrypt(access), decrypt(refresh), baseUrl)
        } catch (_: Exception) {
            clear(context)
            null
        }
    }

    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().commit()
        try {
            val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            if (store.containsAlias(ALIAS)) store.deleteEntry(ALIAS)
        } catch (_: Exception) {
            // Credentials are already cleared from preferences.
        }
    }
}
