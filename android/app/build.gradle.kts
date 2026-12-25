import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing credentials. `android/key.properties` and the keystore it names are
// gitignored — they exist only on the machine that builds a release. A release build
// without them fails at signing time rather than silently falling back to the debug key.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // WHY this stays put: `namespace` is internal. It names the classes inside
    // the APK and never leaves it. The identity that leaves the device is
    // `applicationId` below, and that is the one that matters.
    namespace = "com.sigdetect.sigdetect"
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
        // The installed package identity, and the one string here that is permanent: Play
        // freezes `applicationId` at first publish, and there is no rename path after that.
        //
        // It was `com.sigdetect.sigdetect`, which claims the reverse-domain namespace of
        // sigdetect.com — a domain the operator does not own, and one registered and parked
        // by someone else. An application id that reads as first-party for a domain you do
        // not control is the strongest impersonation signal a submission can carry, and it
        // is the same problem the sibling product had with `com.obsidian.tasks`, which
        // claimed Obsidian.md's own namespace. The id is now Snow Creek's own, which the
        // operator does own, in the same shape the sibling uses.
        //
        // Two things follow from this line:
        //   - App-private storage moves with it: /data/data/<applicationId>/. The
        //     SharedPreferences file names are bare and unaffected, but they now live under
        //     a different directory, so an install from the v1.0.0 GitHub release APK is
        //     orphaned rather than upgraded. That release was published under the old id
        //     and is not replaced; this id is the one that goes to Play.
        //   - `testApplicationId` is not declared anywhere; AGP derives it as
        //     `applicationId + ".test"`.
        applicationId = "com.snowcreeksoftware.sigdetect"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { rootProject.file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }

    applicationVariants.all {
        val variant = this
        outputs.all {
            val output = this as com.android.build.gradle.internal.api.BaseVariantOutputImpl
            val suffix = if (variant.buildType.name == "release") "rel" else "dbg"
            output.outputFileName = "sigdetect-v${variant.versionName}b${variant.versionCode}-${suffix}.apk"
        }
    }
}

flutter {
    source = "../.."
}
