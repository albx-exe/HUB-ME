// Basato sul template ufficiale di Flutter 3.50.1. Differenze: compileSdk 37 e
// desugaring, entrambi richiesti da flutter_local_notifications 23.
import java.util.Properties

plugins {
    id("com.android.application")
    // Va applicato dopo i plugin Gradle di Android e Kotlin.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma fissa: key.properties non sta su Git, lo crea GitHub Actions dai Secrets.
val keyFile = rootProject.file("key.properties")
val keyProps = Properties().apply {
    if (keyFile.exists()) keyFile.inputStream().use { load(it) }
}

android {
    namespace = "it.hubme.hub_me"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "it.hubme.hub_me"
        minSdk = flutter.minSdkVersion // 24 (Android 7.0)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("password")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("password")
            }
        }
    }

    // Il controllo lint di Android si interrompe con un errore interno su una
    // libreria esterna. Il codice è già verificato da flutter analyze e dai
    // test nel workflow, quindi il lint non blocca più la versione release.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    buildTypes {
        release {
            // Senza chiave fissa si usa quella di debug, diversa su ogni computer:
            // basta per le prove, ma non per Google Sign-In.
            signingConfig = signingConfigs.getByName(
                if (keyFile.exists()) "release" else "debug",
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
