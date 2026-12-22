plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.lndlstats.lndl"
    // the camera permission plugin (permission_handler) builds against Android 37 or later; this changes only what the app is
    // built with, not which phones it runs on (minSdk) or how it behaves (targetSdk)
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The store ID. If Google Play already has the older app (org.colebox.magic), use that here instead, so this is an update of it.
        applicationId = "com.lndlstats.app"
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

    // Google Play: release builds are signed with the owner's upload key. The Release job (.github/workflows/release.yml) writes
    // the key from the GitHub secrets to a file and names it in LNDL_UPLOAD_STORE, with its password in LNDL_UPLOAD_PASSWORD
    // (one password: keytool's usual PKCS12 key file has one for the file and the key). Without them (a build on a computer, or
    // the Build job) a release build is signed with the debug key, so `flutter run --release` still works; Play refuses those.
    val uploadStore = System.getenv("LNDL_UPLOAD_STORE")?.takeIf { it.isNotBlank() }
    signingConfigs {
        create("upload") {
            if (uploadStore != null) {
                storeFile = file(uploadStore)
                storePassword = System.getenv("LNDL_UPLOAD_PASSWORD")
                keyAlias = System.getenv("LNDL_UPLOAD_ALIAS")?.takeIf { it.isNotBlank() } ?: "upload"
                keyPassword = System.getenv("LNDL_UPLOAD_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (uploadStore != null) "upload" else "debug")
        }
    }

    // Android's lint check before a release build ("lint vital") crashes inside the web view plugin (Dec 2026, Flutter 3.50: a
    // NoSuchMethodError in lint's own Java parser while it reads webview_flutter_android's AndroidWebkitLibrary.g.kt; a bug in
    // lint, not in the code). The app's own Android code is Flutter's template, so release builds skip that check.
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
