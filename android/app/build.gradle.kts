plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services") apply false
}

if (file("google-services.json").isFile) {
    apply(plugin = "com.google.gms.google-services")
}

android {
    // TODO: adjust to match Cletus Tech's real reverse-domain if different.
    namespace = "com.cletustech.edusphere"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Must stay identical to `namespace` unless you have a reason to split them.
        applicationId = "com.cletustech.edusphere"
        // Firebase Messaging on current versions requires >= 23.
        minSdk = 23
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
        // Lenora's phone build targets the user's 64-bit Android device only.
        // Exclude x86 and 32-bit native libraries bundled by transitive plugins.
        ndk {
            abiFilters += setOf("arm64-v8a")
        }
    }

    signingConfigs {
        // A persistent, committed debug keystore — not the Gradle default,
        // which GitHub Actions regenerates fresh on every run (a new,
        // empty container each time), silently breaking Google Sign-In's
        // SHA-1 registration on every single build. This keystore's
        // credentials are the same well-known ones Android's own default
        // debug keystore uses (alias "androiddebugkey", password
        // "android") — that's intentional; debug keystores are never
        // meant to be secret, only stable.
        getByName("debug") {
            storeFile = file("keystore/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        debug {
            isMinifyEnabled = false
            // No applicationIdSuffix: google-services.json only registers
            // com.cletustech.edusphere (no ".debug" variant added in the
            // Firebase console), so debug must keep the same package name
            // or the Google Services Gradle plugin fails the build with
            // "No matching client found for package name ...debug".
        }
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Version-aligns all `com.google.firebase:firebase-*` artifacts pulled in
    // transitively by the FlutterFire plugins declared in pubspec.yaml.
    implementation(platform("com.google.firebase:firebase-bom:34.12.0"))
    implementation("androidx.multidex:multidex:2.0.1")
}
