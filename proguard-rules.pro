# ---- kotlinx.serialization ----
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.**
-keepclassmembers class com.hisaab.app.data.backup.** {
    *** Companion;
    kotlinx.serialization.KSerializer serializer(...);
}
-keepclasseswithmembers class com.hisaab.app.data.backup.** {
    kotlinx.serialization.KSerializer serializer(...);
}

# ---- Room ----
-keep class * extends androidx.room.RoomDatabase
-dontwarn androidx.room.paging.**

# ---- WorkManager workers are instantiated reflectively ----
-keep class com.hisaab.app.work.** { *; }

# ---- App widget / tile service entry points ----
-keep class com.hisaab.app.widget.** { *; }
