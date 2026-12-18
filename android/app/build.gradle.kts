import java.io.File

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Persistent release signing (v1.1.0 installability fix).
//
// v1.0.2 was signed v2-only with a per-CI-runner debug key and Sheroz's Oppo
// (ColorOS) rejected the fresh install as "package appears to be invalid".
// This config therefore:
//  - enables v1 (JAR) + v2 + v3 signing together for maximum installer
//    compatibility, including older ColorOS package installers;
//  - uses a persistent release keystore when CI provides one via secrets
//    (CHURCH_KEYSTORE_PATH / CHURCH_KEYSTORE_PASSWORD / CHURCH_KEY_ALIAS /
//    CHURCH_KEY_PASSWORD) so future versions upgrade in place;
//  - otherwise falls back to the debug key (still v1+v2+v3). A debug-key
//    build CANNOT upgrade an install signed with a different key: uninstall
//    first. The private key must never be committed to this public repo.
val releaseKeystorePath: String? = System.getenv("CHURCH_KEYSTORE_PATH")
val hasReleaseKeystore =
    !releaseKeystorePath.isNullOrBlank() && File(releaseKeystorePath).exists()

android {
    namespace = "com.churchconnect.manager"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.churchconnect.manager"
        // Android 8.0+ (adaptive launcher icon; covers effectively all
        // phones still in service).
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        getByName("debug") {
            enableV1Signing = true
            enableV2Signing = true
            enableV3Signing = true
        }
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = File(releaseKeystorePath!!)
                storePassword = System.getenv("CHURCH_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("CHURCH_KEY_ALIAS")
                keyPassword = System.getenv("CHURCH_KEY_PASSWORD")
                enableV1Signing = true
                enableV2Signing = true
                enableV3Signing = true
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                if (hasReleaseKeystore) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
        }
    }

    packaging {
        jniLibs {
            // Extract native libraries at install time (legacy packaging).
            // Older ColorOS installers handle this more reliably than
            // page-aligned stored libraries.
            useLegacyPackaging = true
        }
    }

    // Do not embed the AGP dependency-info signing block; it is one of the
    // differences from known-installing APKs on Sheroz's Oppo.
    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }
}

flutter {
    source = "../.."
}
