# Project-specific R8 rules. Flutter's own rules are applied automatically.

# The ads SDK brings WorkManager, whose Room database is created by name
# (WorkDatabase_Impl, through reflection). R8's full mode (AGP 9) removed
# its constructor and the release build crashed at launch (2026-12-08).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
