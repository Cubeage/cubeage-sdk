// Cubeage Android SDK — placeholder build script
// Full implementation coming soon.

plugins {
    id("com.android.library") version "8.2.0"
    id("org.jetbrains.kotlin.android") version "1.9.22"
    `maven-publish`
}

group = "com.cubeage"
version = "0.1.0"

android {
    namespace = "com.cubeage.sdk"
    compileSdk = 34

    defaultConfig {
        minSdk = 21
        targetSdk = 34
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
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.6.2")
}

publishing {
    publications {
        create<MavenPublication>("release") {
            groupId = "com.cubeage"
            artifactId = "sdk-android"
            version = "0.1.0"
        }
    }
}
