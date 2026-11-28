import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kredensial signing release dibaca dari android/key.properties (lokal, tidak
// di-commit) atau dari variabel lingkungan SPENDLY_*. Kalau keduanya tidak ada,
// build release jatuh ke debug signing supaya `flutter run --release` tetap
// bisa dipakai tanpa menyiapkan keystore.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) {
        FileInputStream(file).use { load(it) }
    }
}

fun signingProperty(key: String, envName: String): String? {
    val value = keystoreProperties.getProperty(key) ?: System.getenv(envName)
    return value?.trim()?.takeIf { it.isNotEmpty() }
}

val releaseStoreFileValue = signingProperty("storeFile", "SPENDLY_KEYSTORE_FILE")
val releaseStorePassword = signingProperty("storePassword", "SPENDLY_KEYSTORE_PASSWORD")
val releaseKeyAlias = signingProperty("keyAlias", "SPENDLY_KEY_ALIAS")
val releaseKeyPassword = signingProperty("keyPassword", "SPENDLY_KEY_PASSWORD")

fun resolveStoreFile(path: String): File {
    val file = File(path)
    return if (file.isAbsolute) file else rootProject.file(path)
}

val releaseStoreFile = releaseStoreFileValue?.let(::resolveStoreFile)
val hasReleaseSigning = releaseStoreFile?.exists() == true &&
    releaseStorePassword != null &&
    releaseKeyAlias != null &&
    releaseKeyPassword != null

android {
    namespace = "com.pencatatankeuangan.pencatatan_keuangan"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pencatatankeuangan.pencatatan_keuangan"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // Pakai keystore bersama kalau tersedia supaya APK bisa dipasang
            // menimpa versi lama di HP tanpa menghapus data. Tanpa keystore,
            // build tetap jalan dengan debug signing.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // ML Kit membaca sebagian kelasnya secara refleksi. R8 memangkas
            // kelas itu dan membuat OCR gagal dengan NullPointerException saat
            // gambar diproses, jadi minifikasi dimatikan untuk release.
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // flutter_local_notifications memakai API Java 8+ yang perlu diturunkan.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
