# OpenCV binds its Java classes to libopencv_java4.so by exact name (RegisterNatives in JNI_OnLoad),
# so the class names and the native method names must survive shrinking and renaming in release.
-keep class org.opencv.** { *; }
-keepclasseswithmembernames class org.opencv.** { native <methods>; }
-dontwarn org.opencv.**
