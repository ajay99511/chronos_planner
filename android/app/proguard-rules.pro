# ML Kit text recognition references its Chinese, Devanagari, Japanese and
# Korean recognisers as compile-only options. Only the bundled Latin model is
# used (receipt import, ReceiptCapture), so those classes are absent at run
# time by design; without these rules R8 fails a release build on the missing
# references.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
