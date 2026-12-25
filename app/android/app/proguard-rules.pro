# The body-tracking library is called from its own C++ code, by name.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
# It writes its log through Flogger, which looks up its own parts by name and stops everything when they were renamed.
-keep class com.google.common.flogger.** { *; }
-dontwarn com.google.mediapipe.proto.**
-dontwarn com.google.auto.value.**
-dontwarn javax.annotation.processing.**
-dontwarn javax.lang.model.**
