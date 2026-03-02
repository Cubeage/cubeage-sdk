# Cubeage SDK ProGuard rules

# Keep all SDK public classes and members
-keep class com.cubeage.sdk.** { *; }
-keepnames class com.cubeage.sdk.** { *; }

# Keep Kotlin serialization metadata
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt
-keepclassmembers class kotlinx.serialization.json.** { *** Companion; }
-keepclasseswithmembers class kotlinx.serialization.json.** {
    kotlinx.serialization.KSerializer serializer(...);
}

# Keep OkHttp
-dontwarn okhttp3.**
-dontwarn okio.**
-keep class okhttp3.** { *; }
-keep interface okhttp3.** { *; }

# Keep Google Advertising ID (optional dependency)
-dontwarn com.google.android.gms.ads.identifier.**
-keep class com.google.android.gms.ads.identifier.** { *; }

# Keep Google Play Billing (optional dependency)
-dontwarn com.android.billingclient.**
-keep class com.android.billingclient.** { *; }
