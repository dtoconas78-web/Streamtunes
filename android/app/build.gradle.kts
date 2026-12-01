import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Firebase: procesa android/app/google-services.json (gitignored, se descarga de la consola).
    id("com.google.gms.google-services")
}

// Clave de publicación: android/key.properties (fuera de Git, ver
// docs/PUBLICACION.md). Si no existe, el release se firma con la clave de
// debug, que sirve para probar pero no para subir a Play Store.
val propiedadesClave = Properties()
val archivoClave = rootProject.file("key.properties")
val hayClavePublicacion = archivoClave.exists()
if (hayClavePublicacion) {
    archivoClave.inputStream().use { propiedadesClave.load(it) }
}

android {
    namespace = "com.example.streamtunes_demo"
    // flutter_local_notifications 23.x compila contra SDK 37: hay que fijar
    // compileSdk en 37 (la plataforma android-37.0 está instalada en el SDK).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Requerido por flutter_local_notifications (core library desugaring).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // Atado a Firebase (google-services.json): para cambiarlo, seguir
        // docs/PUBLICACION.md.
        applicationId = "com.example.streamtunes_demo"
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
        if (hayClavePublicacion) {
            create("release") {
                keyAlias = propiedadesClave.getProperty("keyAlias")
                keyPassword = propiedadesClave.getProperty("keyPassword")
                storeFile = rootProject.file(propiedadesClave.getProperty("storeFile"))
                storePassword = propiedadesClave.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(
                if (hayClavePublicacion) "release" else "debug",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // Requerido con isCoreLibraryDesugaringEnabled (ver compileOptions arriba).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
