plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.plymint.plymint"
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
        applicationId = "com.plymint.workshop"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val signingFile = System.getenv("PLYMINT_KEYSTORE")
    if (!signingFile.isNullOrBlank()) {
        signingConfigs.create("plymint") {
            storeFile = file(signingFile)
            storePassword = System.getenv("PLYMINT_STORE_PASSWORD")
            keyAlias = "plymint"
            keyPassword = storePassword
        }
    }
    buildTypes {
        release {
            if (!signingFile.isNullOrBlank()) signingConfig = signingConfigs.getByName("plymint")
        }
        debug { applicationIdSuffix = ".debug" }
    }
}

flutter {
    source = "../.."
}
