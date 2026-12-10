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
    final text = joinWrappedLines((c['fullText'] as String?)?.trim());
    out[frenchKey('$set', '$number')] = FrenchCard(
      c['name'] as String?,
      c['version'] as String?,
      text == null || text.isEmpty ? null : text,
    );
  }
  return out;
}

/// Le texte de LorcanaJSON garde les retours à la ligne de la carte imprimée.
/// On ne garde que ceux qui séparent deux capacités (ligne finie par un point
/// ou une parenthèse, suivie d'une majuscule), et on remplace les autres par
/// une espace.
String? joinWrappedLines(String? text) {
  if (text == null) return null;
  final lines = text.split('\n').map((l) => l.trim()).toList();
  final out = StringBuffer(lines.first);
  for (var i = 1; i < lines.length; i++) {
    final prev = lines[i - 1];
    final next = lines[i];
    final newAbility =
        RegExp(r'[.)!?»]$').hasMatch(prev) &&
        RegExp(r'^[A-ZÀÂÉÈÊÎÔÛÇ0-9«"]').hasMatch(next);
    out.write(newAbility ? '\n' : ' ');
    out.write(next);
  }
  return out.toString();
}
