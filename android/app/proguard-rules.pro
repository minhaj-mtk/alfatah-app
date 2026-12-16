# Flutter Engine & Plugin Wrappers
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**
-keep class androidx.window.** { *; }
-dontwarn androidx.window.**

# Annotations & Reflection Safety
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep @androidx.annotation.Keep class * { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# Firebase / Cloud Firestore / Firebase Auth / Firebase Storage
-keep class com.google.firebase.** { *; }
-keep class com.google.firestore.** { *; }
-keep class com.google.protobuf.** { *; }
-keep class io.grpc.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.firestore.**
-dontwarn io.grpc.**
-dontwarn javax.naming.**
-dontwarn org.codehaus.mojo.animal_sniffer.IgnoreJRERequirement

# Google Play Services & Credentials
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**
-keep class androidx.credentials.** { *; }
-dontwarn androidx.credentials.**

# AndroidX FileProvider & Core (APK Installer / Image Picker / Printing)
-keep class androidx.core.content.FileProvider { *; }
-keep class com.crazecoder.openfile.** { *; }
-dontwarn com.crazecoder.openfile.**
-keep class net.nfet.flutter.printing.** { *; }
-dontwarn net.nfet.flutter.printing.**
-keep class io.flutter.plugins.** { *; }
-keep class com.baseflow.permissionhandler.** { *; }

# Media3 / ExoPlayer (video_player)
-keep class androidx.media3.** { *; }
-dontwarn androidx.media3.**
-keep class com.google.android.exoplayer2.** { *; }
-dontwarn com.google.android.exoplayer2.**

# OkHttp / Okio / Conscrypt / Networking (Dio / HTTP / Cloudinary)
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn org.conscrypt.**
-dontwarn javax.annotation.**
-keepnames class okhttp3.internal.publicsuffix.PublicSuffixDatabase

# Strip verbose debug & verbose Android logs in release APK
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
