# AdMob starts WorkManager before Flutter. Room loads WorkDatabase_Impl with
# Class.newInstance(), and R8 was dropping that constructor, so the app died
# on launch with "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
-keep class androidx.work.impl.** { *; }
-keep class androidx.work.WorkManagerInitializer { *; }

# Firebase discovers Auth, Realtime Database, and Crashlytics by calling the
# no-arg constructor of each ComponentRegistrar. R8 was deleting those
# constructors, so Crashlytics never registered, Firebase.initializeApp threw,
# and that phone never signed in (no user id, no match, no room).
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>();
}
