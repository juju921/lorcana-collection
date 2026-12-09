# Le plugin ML Kit référence les modèles de texte chinois, devanagari,
# japonais et coréen, que l'app n'embarque pas (seul l'alphabet latin sert
# au scan). Sans ces règles, R8 bloque la version release.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
