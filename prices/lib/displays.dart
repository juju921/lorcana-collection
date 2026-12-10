/// Choisit l'image de la boîte (display) de chaque set, à partir du
/// catalogue TCGplayer publié chaque jour par tcgcsv.com.
library;

/// Un groupe TCGplayer (un set). Pour les sets principaux, l'abréviation est
/// le numéro du set, qui est aussi le code Lorcast (« 1 », « 9 », « Q1 »).
class TcgGroup {
  final int groupId;
  final String name;
  final String? abbreviation;
  const TcgGroup(this.groupId, this.name, this.abbreviation);
}

class TcgProduct {
  final int productId;
  final String name;
  final String? imageUrl;
  const TcgProduct(this.productId, this.name, this.imageUrl);
}

String _norm(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

/// Le groupe TCGplayer d'un set Lorcast : même code, sinon même nom.
TcgGroup? groupForSet(String code, String name, List<TcgGroup> groups) {
  for (final g in groups) {
    if (g.abbreviation != null && _norm(g.abbreviation!) == _norm(code)) {
      return g;
    }
  }
  for (final g in groups) {
    if (_norm(g.name) == _norm(name)) return g;
  }
  return null;
}

/// La boîte de boosters du set (« … Booster Box » ou « … Booster Display »),
/// sans les cartons de plusieurs boîtes. À défaut, le booster seul.
TcgProduct? displayProduct(List<TcgProduct> products) {
  bool usable(TcgProduct p) => p.imageUrl != null && p.imageUrl!.isNotEmpty;
  final excluded = RegExp(r'case|japanese|bundle|half|set of', caseSensitive: false);
  final box = RegExp(r'booster (box|display)\b', caseSensitive: false);
  final pack = RegExp(r'booster pack\b', caseSensitive: false);
  for (final re in [box, pack]) {
    for (final p in products) {
      if (usable(p) && re.hasMatch(p.name) && !excluded.hasMatch(p.name)) {
        return p;
      }
    }
  }
  return null;
}

/// Image en grand format (« _200w » devient « _in_1000x1000 »).
String largeImage(String url) => url.replaceFirst('_200w', '_in_1000x1000');

/// Empreinte courte (FNV-1a 32 bits) du contenu d'un fichier.
String contentHash(List<int> bytes) {
  var h = 0x811c9dc5;
  for (final b in bytes) {
    h = ((h ^ b) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}
