# Flutter — keep generated Dart/Flutter glue code
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# Flutter secure storage
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Google Sign-In
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**

# RevenueCat
-keep class com.revenuecat.purchases.** { *; }

# Hive
-keep class com.hivedb.** { *; }
-keep class ** extends com.hivedb.hive.** { *; }

# Workmanager
-keep class androidx.work.** { *; }
-dontwarn androidx.work.**

# Google Mobile Ads
-keep class com.google.android.gms.ads.** { *; }

# Health Connect
-keep class androidx.health.** { *; }
-dontwarn androidx.health.**

# Kotlin
-dontwarn kotlin.**
-keep class kotlin.** { *; }

# Suppress warnings for optional dependencies
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# Flutter Unity Widget
-keep class com.xraph.plugin.flutter_unity_widget.** { *; }
-dontwarn com.xraph.plugin.flutter_unity_widget.**

# Preserve annotations, signatures, and line numbers for de-obfuscated crashlytics stacks
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepattributes SourceFile,LineNumberTable

# Strip Android logging in release builds to eliminate diagnostics leaks
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
    public static int w(...);
}

