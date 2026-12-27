# Keep Flutter and local-notifications receivers / reflection classes in R8 release builds.
-keep class id.rusdi.orbit_alarm.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keepclassmembers class * {
    @androidx.annotation.Keep <fields>;
    @androidx.annotation.Keep <methods>;
}
-dontwarn com.google.gson.**
