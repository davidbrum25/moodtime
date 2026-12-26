# Moodtime — Release ProGuard / R8 rules

# Preserve Flutter embedding and plugin registrant
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Preserve Moodtime native entrypoints, widget receiver, and background worker
-keep class ar.brusan.moodtime.MainActivity { *; }
-keep class ar.brusan.moodtime.MoodtimeWidgetProvider { *; }
-keep class ar.brusan.moodtime.WeatherSyncWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
    *;
}

# Preserve flutter_local_notifications & Gson serialization models
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
-dontwarn sun.misc.**
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-keepclassmembers,allowobfuscation class * {
    @com.google.gson.annotations.SerializedName <fields>;
}

# Preserve WorkManager reflective constructors & Room/Worker metadata
-keep class androidx.work.** { *; }
-keep class * extends androidx.work.Worker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}
-keep class * extends androidx.work.ListenableWorker {
    public <init>(android.content.Context, androidx.work.WorkerParameters);
}

# Preserve @Keep annotated classes and members
-keep @androidx.annotation.Keep class * { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}

# Preserve Kotlin metadata for reflection-based serializers/plugins
-keep class kotlin.Metadata { *; }
