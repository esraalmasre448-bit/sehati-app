plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("com.google.gms.google-services")
}
val pushWorkerUrl = (System.getenv("PUSH_WORKER_URL") ?: "")
    .replace("\\", "\\\\").replace("\"", "\\\"")

android {
    namespace = "com.sehati.app"
    compileSdk = 34
    defaultConfig {
        applicationId = "com.sehati.app"
        minSdk = 24
        targetSdk = 34
        // Kotlin becomes the production Android target again. Keep upgrades
        // monotonic relative to the Flutter migration's independently numbered builds.
        val runNumber = (System.getenv("GITHUB_RUN_NUMBER") ?: "1").toInt()
        versionCode = 200000 + runNumber
        versionName = "2.0." + runNumber
        buildConfigField("String", "PUSH_WORKER_URL", "\"$pushWorkerUrl\"")
    }
    signingConfigs {
        create("fixed") {
            storeFile = file("sehati.keystore")
            storeType = "PKCS12"
            storePassword = System.getenv("KS_PASS")
            keyAlias = "sehati"
            keyPassword = System.getenv("KS_PASS")
        }
    }
    buildTypes {
        debug {
            if (file("sehati.keystore").exists()) {
                signingConfig = signingConfigs.getByName("fixed")
            }
        }
        release {
            isMinifyEnabled = false
            if (file("sehati.keystore").exists()) {
                signingConfig = signingConfigs.getByName("fixed")
            }
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    composeOptions { kotlinCompilerExtensionVersion = "1.5.14" }
}
dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.06.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.9.0")
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("androidx.security:security-crypto:1.1.0-alpha06")
    implementation(platform("com.google.firebase:firebase-bom:33.1.2"))
    implementation("com.google.firebase:firebase-auth-ktx")
    implementation("com.google.firebase:firebase-firestore-ktx")
    implementation("com.google.firebase:firebase-messaging")
    implementation("com.google.android.gms:play-services-location:21.3.0")
    testImplementation("junit:junit:4.13.2")
}
