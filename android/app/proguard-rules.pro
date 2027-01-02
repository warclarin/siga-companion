# Flutter's Gradle plugin picks this file up for release builds.
# The text reader can also be told to read these scripts. The app only reads
# Latin letters, so their code is left out.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# The text reader makes these by name while the app runs, so a release build
# would remove their constructors as unused. Scanning then fails, and only there.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    void <init>();
}
