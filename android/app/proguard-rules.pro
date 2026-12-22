# Rohingya Keyboard by RLI: release shrinking rules.
# The native engine is called through JNI: keep the names of the native methods.
-keepclasseswithmembernames class com.shofialom.rohingyakeyboard.Engine { native <methods>; }
# The application screens call the bridge from the local page by method name.
-keepclassmembers class com.shofialom.rohingyakeyboard.SetupActivity$Bridge { @android.webkit.JavascriptInterface <methods>; }
# The input method service and the activity are started by the system by name (kept by the default rules; stated here for clarity).
-keep class com.shofialom.rohingyakeyboard.RohingyaIme
-keep class com.shofialom.rohingyakeyboard.SetupActivity
# No stack traces are logged, so line numbers are not needed in the release build.
-dontwarn org.json.**
