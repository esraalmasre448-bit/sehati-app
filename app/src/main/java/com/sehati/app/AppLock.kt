package com.sehati.app

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.util.Base64
import androidx.compose.foundation.Image
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.security.SecureRandom
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

/** تخزين رمز القفل على الجوال فقط، مشفّراً (لا يُخزَّن الرمز نفسه). */
object AppLockStore {
    private const val FILE = "applock_secure_v2"
    private const val LEGACY_FILE = "applock"
    private const val MAX_FAILS = 5
    private const val ITERATIONS = 120_000
    private const val KEY_BITS = 256

    private fun legacy(c: Context) = c.getSharedPreferences(LEGACY_FILE, Context.MODE_PRIVATE)

    private fun secure(c: Context): android.content.SharedPreferences {
        val masterKey = androidx.security.crypto.MasterKey.Builder(c)
            .setKeyScheme(androidx.security.crypto.MasterKey.KeyScheme.AES256_GCM)
            .build()
        return androidx.security.crypto.EncryptedSharedPreferences.create(
            c,
            FILE,
            masterKey,
            androidx.security.crypto.EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
            androidx.security.crypto.EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
        )
    }

    fun enabled(c: Context): Boolean = try {
        secure(c).getString("hash", null) != null || legacy(c).getString("hash", null) != null
    } catch (_: Exception) {
        // Fail closed if Android Keystore cannot read the protected lock state.
        true
    }

    fun bioOn(c: Context): Boolean = try {
        secure(c).getBoolean("bio", legacy(c).getBoolean("bio", false))
    } catch (_: Exception) { false }

    fun setBio(c: Context, v: Boolean) { secure(c).edit().putBoolean("bio", v).apply() }
    fun resetFails(c: Context) {
        try { secure(c).edit().putInt("fails", 0).commit() } catch (_: Exception) { /* Keep the lock closed if secure state is unavailable. */ }
    }
    fun clear(c: Context) {
        try { secure(c).edit().clear().commit() } catch (_: Exception) { /* Keystore may be unavailable. */ }
        legacy(c).edit().clear().commit()
    }
    fun maxFails(): Int = MAX_FAILS

    fun addFail(c: Context): Int {
        return try {
            val prefs = secure(c)
            val n = (prefs.getInt("fails", 0) + 1).coerceAtMost(MAX_FAILS)
            if (!prefs.edit().putInt("fails", n).commit()) MAX_FAILS else n
        } catch (_: Exception) {
            // Storage errors must never grant access; force the existing sign-out path.
            MAX_FAILS
        }
    }

    private fun derive(code: String, salt: ByteArray): ByteArray {
        val spec = PBEKeySpec(code.toCharArray(), salt, ITERATIONS, KEY_BITS)
        return try {
            SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                .generateSecret(spec).encoded
        } finally {
            spec.clearPassword()
        }
    }

    fun set(c: Context, code: String) {
        require(validCode(code)) { "PIN must contain 4–32 characters." }
        val salt = ByteArray(16).also { SecureRandom().nextBytes(it) }
        val prefs = secure(c)
        val biometricWasEnabled = prefs.getBoolean("bio", legacy(c).getBoolean("bio", false))
        val saved = prefs.edit()
            .putString("salt", Base64.encodeToString(salt, Base64.NO_WRAP))
            .putString("hash", Base64.encodeToString(derive(code, salt), Base64.NO_WRAP))
            .putInt("fails", 0)
            .putBoolean("bio", biometricWasEnabled)
            .commit()
        check(saved) { "Could not securely save the app lock." }
    }

    private fun legacyCheck(c: Context, code: String): Boolean {
        return try {
            val old = legacy(c)
            val saltText = old.getString("salt", null) ?: return false
            val expectedText = old.getString("hash", null) ?: return false
            val spec = PBEKeySpec(code.toCharArray(), Base64.decode(saltText, Base64.NO_WRAP), 20_000, 256)
            val actual = try {
                SecretKeyFactory.getInstance("PBKDF2WithHmacSHA1").generateSecret(spec).encoded
            } finally { spec.clearPassword() }
            java.security.MessageDigest.isEqual(actual, Base64.decode(expectedText, Base64.NO_WRAP))
        } catch (_: Exception) { false }
    }

    fun check(c: Context, code: String): Boolean {
        return try {
            val prefs = secure(c)
            if (prefs.getInt("fails", 0) >= MAX_FAILS) return false
            val saltText = prefs.getString("salt", null)
            val hashText = prefs.getString("hash", null)
            if (saltText != null && hashText != null) {
                val actual = derive(code, Base64.decode(saltText, Base64.NO_WRAP))
                java.security.MessageDigest.isEqual(actual, Base64.decode(hashText, Base64.NO_WRAP))
            } else if (legacyCheck(c, code)) {
                // Upgrade an existing installation's weaker legacy hash after a valid PIN entry.
                set(c, code)
                true
            } else false
        } catch (_: Exception) { false }
    }

    fun validCode(code: String): Boolean = code.length in 4..32

    /** Android biometric prompt; retain PIN fallback on unsupported devices. */
    fun bioAvailable(c: Context): Boolean {
        return try {
            androidx.biometric.BiometricManager.from(c).canAuthenticate(
                androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_WEAK
            ) == androidx.biometric.BiometricManager.BIOMETRIC_SUCCESS
        } catch (_: Exception) { false }
    }
}

fun askBiometric(c: Context, onOk: () -> Unit, onMsg: (String) -> Unit) {
    val activity = c as? FragmentActivity
    if (activity == null || !AppLockStore.bioAvailable(c)) {
        onMsg("التحقق الحيوي غير متاح، استخدم الرمز")
        return
    }
    try {
        val prompt = BiometricPrompt(
            activity,
            ContextCompat.getMainExecutor(c),
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    AppLockStore.resetFails(c)
                    onOk()
                }
                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (errorCode != BiometricPrompt.ERROR_USER_CANCELED &&
                        errorCode != BiometricPrompt.ERROR_NEGATIVE_BUTTON &&
                        errorCode != BiometricPrompt.ERROR_CANCELED) {
                        onMsg("تعذر التحقق الحيوي، استخدم الرمز")
                    }
                }
                override fun onAuthenticationFailed() {
                    onMsg("لم يتم التعرف، حاول مرة أخرى أو استخدم الرمز")
                }
            }
        )
        prompt.authenticate(
            BiometricPrompt.PromptInfo.Builder()
                .setTitle("فتح التطبيق")
                .setSubtitle("تحقق من هويتك للمتابعة")
                .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK)
                .setNegativeButtonText("استخدام الرمز")
                .build()
        )
    } catch (_: Exception) {
        onMsg("تعذر استخدام التحقق الحيوي، استخدم الرمز")
    }
}

@Composable
fun LockScreen(onUnlock: () -> Unit, onForgot: () -> Unit) {
    val ctx = LocalContext.current
    var code by remember { mutableStateOf("") }
    var msg by remember { mutableStateOf("") }
    val bio = AppLockStore.bioOn(ctx) && AppLockStore.bioAvailable(ctx)
    LaunchedEffect(Unit) {
        if (bio) askBiometric(ctx, onUnlock) { msg = it }
    }
    Column(
        Modifier.fillMaxSize().background(BBg).padding(24.dp).verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Image(painterResource(R.drawable.ic_launcher), null, Modifier.size(120.dp))
        Spacer(Modifier.height(16.dp))
        Text("التطبيق مقفل", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = BText)
        Text("أدخل رمز القفل للمتابعة", color = BMuted)
        Spacer(Modifier.height(16.dp))
        Field(code, { code = it; msg = "" }, "رمز القفل", password = true)
        if (msg.isNotEmpty()) {
            Spacer(Modifier.height(8.dp))
            Text(msg, color = BDanger)
        }
        Spacer(Modifier.height(12.dp))
        RedButton("فتح") {
            if (AppLockStore.check(ctx, code)) {
                AppLockStore.resetFails(ctx)
                onUnlock()
            } else {
                val n = AppLockStore.addFail(ctx)
                code = ""
                if (n >= AppLockStore.maxFails()) onForgot()
                else msg = "رمز غير صحيح (المحاولات المتبقية: ${AppLockStore.maxFails() - n})"
            }
        }
        if (bio) {
            Spacer(Modifier.height(8.dp))
            OutlinedButton(
                onClick = { askBiometric(ctx, onUnlock) { msg = it } },
                modifier = Modifier.fillMaxWidth().height(48.dp)
            ) {
                Icon(Icons.Filled.Fingerprint, null, tint = BText)
                Spacer(Modifier.width(8.dp))
                Text("استخدام البصمة", color = BText)
            }
        }
        TextButton(onClick = onForgot) { Text("نسيت الرمز؟ سجّل خروج", color = BMuted) }
    }
}

/** قسم إعدادات القفل داخل صفحة الملف الشخصي. */
@Composable
fun AppLockSection() {
    val ctx = LocalContext.current
    var enabled by remember { mutableStateOf(AppLockStore.enabled(ctx)) }
    var bio by remember { mutableStateOf(AppLockStore.bioOn(ctx)) }
    var dialog by remember { mutableStateOf("") }
    var old by remember { mutableStateOf("") }
    var a by remember { mutableStateOf("") }
    var b by remember { mutableStateOf("") }
    var err by remember { mutableStateOf("") }
    val canBio = AppLockStore.bioAvailable(ctx)

    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (!enabled) {
            OutlinedButton(
                onClick = { old = ""; a = ""; b = ""; err = ""; dialog = "set" },
                modifier = Modifier.fillMaxWidth().height(48.dp)
            ) {
                Icon(Icons.Filled.Lock, null, tint = BText)
                Spacer(Modifier.width(8.dp))
                Text("تفعيل قفل التطبيق", color = BText)
            }
        } else {
            Text("قفل التطبيق: مفعّل", color = BGreen)
            OutlinedButton(
                onClick = { old = ""; a = ""; b = ""; err = ""; dialog = "set" },
                modifier = Modifier.fillMaxWidth().height(48.dp)
            ) { Text("تغيير رمز القفل", color = BText) }
            if (canBio) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text("فتح بالبصمة", color = BText, modifier = Modifier.weight(1f))
                    Switch(
                        checked = bio,
                        onCheckedChange = { value ->
                            if (value) {
                                askBiometric(ctx, {
                                    AppLockStore.setBio(ctx, true)
                                    bio = true
                                }) { err = it }
                            } else {
                                AppLockStore.setBio(ctx, false)
                                bio = false
                            }
                        },
                        colors = SwitchDefaults.colors(checkedTrackColor = BRed)
                    )
                }
            }
            OutlinedButton(
                onClick = { old = ""; err = ""; dialog = "off" },
                modifier = Modifier.fillMaxWidth().height(48.dp)
            ) { Text("إيقاف القفل", color = BDanger) }
        }
    }

    if (dialog == "set") {
        AlertDialog(
            onDismissRequest = { dialog = "" },
            containerColor = BCard,
            title = { Text(if (enabled) "تغيير رمز القفل" else "تفعيل قفل التطبيق", color = BText) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    if (enabled) Field(old, { old = it; err = "" }, "الرمز الحالي", password = true)
                    Field(a, { a = it; err = "" }, "الرمز الجديد", password = true)
                    Field(b, { b = it; err = "" }, "أعد كتابة الرمز", password = true)
                    Text("من 4 إلى 32 خانة، يمكن استخدام أرقام وحروف. احفظه جيداً.", color = BMuted, fontSize = 13.sp)
                    if (err.isNotEmpty()) Text(err, color = BDanger)
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    if (enabled && !AppLockStore.check(ctx, old)) err = "الرمز الحالي غير صحيح"
                    else if (!AppLockStore.validCode(a)) err = "الرمز يجب أن يكون من 4 إلى 32 خانة"
                    else if (a != b) err = "الرمزان غير متطابقين"
                    else {
                        AppLockStore.set(ctx, a)
                        enabled = true
                        dialog = ""
                    }
                }) { Text("حفظ", color = BRed) }
            },
            dismissButton = { TextButton(onClick = { dialog = "" }) { Text("إلغاء", color = BMuted) } }
        )
    }

    if (dialog == "off") {
        AlertDialog(
            onDismissRequest = { dialog = "" },
            containerColor = BCard,
            title = { Text("إيقاف القفل", color = BText) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Field(old, { old = it; err = "" }, "اكتب الرمز الحالي", password = true)
                    if (err.isNotEmpty()) Text(err, color = BDanger)
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    if (AppLockStore.check(ctx, old)) {
                        AppLockStore.clear(ctx)
                        enabled = false
                        bio = false
                        dialog = ""
                    } else err = "الرمز غير صحيح"
                }) { Text("إيقاف", color = BRed) }
            },
            dismissButton = { TextButton(onClick = { dialog = "" }) { Text("إلغاء", color = BMuted) } }
        )
    }
}
