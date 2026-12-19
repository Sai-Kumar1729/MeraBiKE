import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase (phone sign-in + cloud copy) is configured by the owner's
// google-services.json. Without it the app builds and runs with everything
// on the phone, and sign-in is hidden.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// The release key, from android/key.properties (never in git; see
// docs/release-signing.md). Without it, release builds keep the laptop's
// debug key so they still install over earlier test APKs.
val releaseKey = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "com.merabike.mera_bike"
    // flutter_local_notifications 23 compiles against Android 17 (API 37),
    // and an app must compile against at least what its plugins do. This
    // changes no behaviour on the phone (targetSdk stays Flutter's).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications uses java.time on older Androids.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.merabike.mera_bike"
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
        if (releaseKey.isNotEmpty()) {
            create("release") {
                storeFile = rootProject.file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseKey.isNotEmpty()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    // Release builds run Android lint over every plugin. On JDK 17 its run
    // over firebase_core crashes (lint calls List.removeLast(), a Java 21
    // method). The app's code is checked by `flutter analyze` and the tests.
    lint {
        checkReleaseBuilds = false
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// Release APKs are for phones: 32- and 64-bit ARM (build with
// --target-platform android-arm,android-arm64). Plugin libraries for other
// ABIs are left out, so no device picks a folder without the Flutter
// engine (the crash a 64-bit-only APK caused on 32-bit phones).
androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        variant.packaging.jniLibs.excludes.addAll(
            listOf("lib/x86_64/**", "lib/x86/**"),
        )
    }
}
