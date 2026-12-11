# R8 keep rules. Flutter's embedding and plugins rely on reflection for
# their generated registrants; the default optimize rules handle AndroidX.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**
