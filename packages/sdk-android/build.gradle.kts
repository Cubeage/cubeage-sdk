plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.serialization")
    `maven-publish`
}

group = "com.cubeage"
version = "1.0.0"

android {
    namespace = "com.cubeage.sdk"
    compileSdk = 35

    defaultConfig {
        minSdk = 23  // Android 6.0+
        targetSdk = 35
        consumerProguardFiles("consumer-rules.pro")
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")

    // Optional: Google Play Advertising ID (GAID for Singular attribution)
    compileOnly("com.google.android.gms:play-services-ads-identifier:18.1.0")

    // Optional: Google Play Billing (for IAP)
    compileOnly("com.android.billingclient:billing-ktx:7.0.0")
}

publishing {
    publications {
        create<MavenPublication>("release") {
            groupId = "com.cubeage"
            artifactId = "sdk-android"
            version = "1.0.0"
        }
    }
}
