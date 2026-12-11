# Aturan ProGuard / R8 untuk APK rilis PharmaPOS
# Menjaga kelas plugin native agar tidak terhapus saat shrink/minify.

-keep class id.pharmapos.app.** { *; }

# Flutter & JNI
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn com.google.android.play.core.**

# SQLite / Drift / sqlite3_flutter_libs
-keep class eu.simonbinder.sqlite3_flutter_libs.** { *; }
-keep class com.tekartik.sqflite.** { *; }

# Mobile Scanner (CameraX & ML Kit Barcode)
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**

# Flutter Secure Storage & Tink / Keystore
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.crypto.tink.**

# Print Bluetooth Thermal & Share Plus
-keep class app.mylekha.client.print_bluetooth_thermal.** { *; }
-keep class dev.fluttercommunity.plus.share.** { *; }
