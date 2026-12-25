# The body-tracking library is called from its own C++ code, by name.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
-dontwarn com.google.mediapipe.proto.**
-dontwarn com.google.auto.value.**
-dontwarn javax.annotation.processing.**
-dontwarn javax.lang.model.**
