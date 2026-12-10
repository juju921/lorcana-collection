/// Textes français des cartes, à partir du fichier `allCards.json` de
/// LorcanaJSON (https://lorcanajson.org), associés aux cartes Lorcast par le
/// code du set et le numéro de collection.
library;

class FrenchCard {
  final String? name;
  final String? version;
  final String? text;
  const FrenchCard(this.name, this.version, this.text);
}

String frenchKey(String setCode, String number) =>
    '${setCode.trim().toLowerCase()}|${number.trim().replaceFirst(RegExp(r'^0+(?=\d)'), '')}';

/// Index « set|numéro » → textes français.
Map<String, FrenchCard> frenchIndex(Map json) {
  final out = <String, FrenchCard>{};
  for (final c in (json['cards'] as List? ?? const [])) {
    if (c is! Map) continue;
    final set = c['setCode'];
    final number = c['number'];
    if (set == null || number == null) continue;
    final text = (c['fullText'] as String?)?.trim();
    out[frenchKey('$set', '$number')] = FrenchCard(
      c['name'] as String?,
      c['version'] as String?,
      text == null || text.isEmpty ? null : text,
    );
  }
  return out;
}
