import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val worldEnabled = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").any { String(Base64.getDecoder().decode(it)) == "BUNLY_WORLD_PREVIEW=true" }

android {
    namespace = "app.bunly.bunly"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    // Optional offline Japanese pack, staged outside the source tree.
    sourceSets["main"].assets.srcDir(rootProject.file("../build/tutor/models"))
    if (worldEnabled) {
        val world = rootProject.file("../build/world/assets")
        check(world.resolve("world/manifest.json").isFile) { "Run npm run world:build first" }
        sourceSets["main"].assets.srcDir(world)
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.bunly.bunly"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 21)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.webkit:webkit:1.14.0")
    implementation("net.java.dev.jna:jna:5.18.1@aar")
    implementation("com.alphacephei:vosk-android:0.3.75@aar")
    implementation("com.google.mlkit:digital-ink-recognition:18.1.0")
    implementation("com.google.mlkit:text-recognition-japanese:16.0.1")
}
