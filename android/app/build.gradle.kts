import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing is read from android/key.properties, which is git-ignored and
// must never be committed. Absent (a normal dev checkout), release builds fall
// back to the debug key and the guard below refuses to let that ship.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) {
        file.inputStream().use { load(it) }
    }
}
val hasReleaseSigning = keystoreProperties.containsKey("storeFile")

android {
    namespace = "io.github.ajay99511.chronos_planner"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications: it uses java.time on API
        // levels below 26, and minSdk here is 24.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // Permanent: once a build is published this can never change without
        // losing the listing and every installed user. Reverse-DNS of a
        // namespace we control (github.com/ajay99511) rather than a domain, so
        // it stays valid without a DNS renewal. The release guard below keeps
        // the template's `com.example.*` from ever reappearing here.
        applicationId = "io.github.ajay99511.chronos_planner"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = keystoreProperties.getProperty("storeFile")
                    ?.let { rootProject.file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                // Keeps `flutter run --release` working locally; the guard below
                // stops an unsigned-for-distribution artifact being mistaken for
                // a shippable one.
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

// Fails loudly rather than shipping something Play will reject or that is
// signed with a key anyone can reproduce. Runs only for bundles and release
// APKs, so ordinary development is untouched.
tasks.matching { it.name == "bundleRelease" || it.name == "assembleRelease" }
    .configureEach {
        doFirst {
            val bypass = project.findProperty("allowUnshippableRelease") == "true"
            val problems = mutableListOf<String>()
            if (android.defaultConfig.applicationId?.startsWith("com.example") == true) {
                problems += "applicationId is still '${android.defaultConfig.applicationId}'. " +
                    "Google Play rejects com.example.*; set a domain you control " +
                    "in android/app/build.gradle.kts (and the matching namespace)."
            }
            if (!hasReleaseSigning) {
                problems += "No android/key.properties, so this build is signed with the " +
                    "debug key and cannot be distributed. See android/key.properties.example."
            }
            // Audio bundled for development whose distribution rights are not
            // cleared. See android/app/unlicensed-audio.txt.
            val rawDir = file("src/main/res/raw")
            val unlicensed = file("unlicensed-audio.txt").takeIf { it.exists() }
                ?.readLines()
                ?.map { it.trim() }
                ?.filter { it.isNotEmpty() && !it.startsWith("#") }
                ?.filter { rawDir.resolve(it).exists() }
                .orEmpty()
            if (unlicensed.isNotEmpty()) {
                problems += "Bundled audio is not cleared for distribution: " +
                    unlicensed.joinToString(", ") + ". Replace it with licensed " +
                    "audio or remove it; see android/app/unlicensed-audio.txt."
            }
            if (problems.isNotEmpty()) {
                val detail = problems.joinToString("\n  - ")
                if (bypass) {
                    logger.warn(
                        "WARNING: this release cannot be distributed:\n  - " + detail,
                    )
                } else {
                    throw GradleException(
                        "Release build blocked:\n  - " + detail +
                            "\n\nTo build anyway, for local verification only, pass " +
                            "-PallowUnshippableRelease=true",
                    )
                }
            }
        }
    }

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
