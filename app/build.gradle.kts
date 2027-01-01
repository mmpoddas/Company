import java.io.File

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

val releaseKeystoreFile = File(System.getProperty("user.home"), ".mishraa-keystore/mishraa-release.jks")
val hasLocalKeystore = releaseKeystoreFile.exists()

android {
    namespace = "com.mishraa.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.mishraa.app"
        minSdk = 24
        targetSdk = 35
        versionCode = 10100
        versionName = "1.1.0"

        vectorDrawables {
            useSupportLibrary = true
        }

        // Public Firebase Web App config for ms-dev-os-2026 (NOT a secret — enforced by firestore.rules)
        buildConfigField("String", "FIREBASE_PROJECT_ID", "\"ms-dev-os-2026\"")
        buildConfigField("String", "FIREBASE_API_KEY", "\"AIzaSyBYsfpS8eqYZx9LnMVymVvPuE86gsQSOdY\"")
        buildConfigField("String", "GITHUB_OWNER", "\"mmpoddas\"")
        buildConfigField("String", "GITHUB_REPO", "\"Company\"")
        buildConfigField("String", "UPDATE_JSON_URL", "\"https://mmpoddas.github.io/Company/version.json\"")
        buildConfigField("String", "RELEASES_API_URL", "\"https://api.github.com/repos/mmpoddas/Company/releases/latest\"")
    }

    signingConfigs {
        if (hasLocalKeystore) {
            create("release") {
                storeFile = releaseKeystoreFile
                storePassword = System.getenv("MISHRAA_STORE_PASS") ?: "mishraa2026"
                keyAlias = System.getenv("MISHRAA_KEY_ALIAS") ?: "mishraa"
                keyPassword = System.getenv("MISHRAA_KEY_PASS") ?: "mishraa2026"
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfig = if (hasLocalKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.10.01")
    implementation(composeBom)
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.6")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.6")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("io.coil-kt:coil-compose:2.7.0")
}
