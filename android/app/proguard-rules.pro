# ML Kit text recognition references its Chinese, Devanagari, Japanese and
# Korean recognisers as compile-only options. Only the bundled Latin model is
# used (receipt import, ReceiptCapture), so those classes are absent at run
# time by design; without these rules R8 fails a release build on the missing
# references.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit finds its components by reflection: ComponentDiscovery reads the
# registrar class names from the manifest and calls their no-argument
# constructors, and the recogniser's internals are built the same way. R8
# cannot see those uses, so without these rules a release build strips the
# constructors and text recognition fails on its first call
# ("NoSuchMethodException: ...CommonComponentRegistrar.<init>", then a
# NullPointerException in the recogniser). Debug builds are not shrunk, so
# this showed only in release: photos, camera and scanned PDFs failed on a
# phone while text-layer PDFs (and Windows, which has no OCR) worked.
# Verified on an emulator with a release build, 2026-12-26.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_bundled_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_common.** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
