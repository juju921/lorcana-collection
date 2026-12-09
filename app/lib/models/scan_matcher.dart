import 'lorcana_card.dart';

/// Résultat de la lecture d'une carte.
class ScanMatch {
  const ScanMatch(this.candidates, {this.language, this.exact = false});

  /// Cartes possibles, la plus probable en premier.
  final List<LorcanaCard> candidates;

  /// Langue lue sur la carte (EN, FR, DE, IT…), si trouvée.
  final String? language;

  /// Vrai si le numéro et le set ont été lus : la carte est sûre.
  final bool exact;
}

/// Retrouve une carte à partir du texte lu par l'OCR, ou d'une saisie rapide.
///
/// Le bas de chaque carte porte « 123/204 • FR • 7 » : numéro, langue, set.
/// Ce repère ne dépend pas de la langue de la carte, on le cherche d'abord.
/// Sinon on compare le nom (cartes anglaises seulement, nos données sont en
/// anglais).
class ScanMatcher {
  ScanMatcher(this.cards)
    : _byKey = {
        for (final c in cards)
          '${c.setCode.toUpperCase()}#${c.collectorNumberValue}': c,
      };

  final List<LorcanaCard> cards;
  final Map<String, LorcanaCard> _byKey;

  static final _footer = RegExp(
    // L'OCR lit souvent mal les petits points « • » : on accepte jusqu'à
    // quatre caractères quelconques entre les morceaux.
    r'(\d{1,3})\s*/\s*[A-Z]?\d{1,3}[^A-Za-z0-9]{0,4}([A-Z]{2})[^A-Za-z0-9]{0,4}([A-Z]{0,3}\d{1,3})\b',
    caseSensitive: false,
  );

  /// Seulement « 123/204 » : le numéro est lisible mais pas le set.
  static final _numberOnly = RegExp(r'(?<!\d)(\d{1,3})\s*/\s*(\d{2,3})(?!\d)');
  static final _quick = RegExp(
    r'^\s*([A-Za-z]{0,3}\d{1,3})\s*[-–—/#: ]\s*(\d{1,3})\s*$',
  );

  LorcanaCard? byNumber(String setCode, int number) =>
      _byKey['${setCode.toUpperCase()}#$number'];

  /// Saisie rapide « set-numéro », par exemple « 7-123 ».
  LorcanaCard? quickEntry(String input) {
    final m = _quick.firstMatch(input);
    if (m == null) return null;
    return byNumber(m.group(1)!, int.parse(m.group(2)!));
  }

  /// La carte trouvée suivie de ses autres versions (même nom complet dans
  /// d'autres sets, version Enchantée…), pour laisser choisir la bonne.
  List<LorcanaCard> withVariants(LorcanaCard card) => [
    card,
    for (final c in cards)
      if (c.id != card.id && c.fullName == card.fullName) c,
  ];

  ScanMatch match(String ocrText) {
    final text = ocrText.replaceAll('\n', ' ');
    for (final m in _footer.allMatches(text)) {
      final number = int.parse(m.group(1)!);
      final lang = m.group(2)!.toUpperCase();
      final set = m.group(3)!.toUpperCase();
      final card = byNumber(set, number);
      if (card != null) {
        return ScanMatch(withVariants(card), language: lang, exact: true);
      }
    }
    // Pas de set lisible : on combine le numéro (valable quelle que soit la
    // langue de la carte) et les mots du nom (cartes anglaises).
    final byName = _byName(ocrText);
    final byNum = _byNumberOnly(text);
    if (byNum.isEmpty) return ScanMatch(byName);
    final nameIds = byName.map((c) => c.id).toSet();
    final both = byNum.where((c) => nameIds.contains(c.id)).toList();
    if (both.isNotEmpty) return ScanMatch(both);
    return ScanMatch([...byName, ...byNum].take(12).toList());
  }

  /// Cartes des sets principaux qui portent ce numéro, de la plus récente à
  /// la plus ancienne.
  List<LorcanaCard> _byNumberOnly(String text) {
    final found = <LorcanaCard>[];
    for (final m in _numberOnly.allMatches(text)) {
      final number = int.parse(m.group(1)!);
      final total = int.parse(m.group(2)!);
      if (number == 0 || number > total + 30) continue;
      for (final c in cards) {
        if (c.collectorNumberValue == number &&
            int.tryParse(c.setCode) != null &&
            !found.contains(c)) {
          found.add(c);
        }
      }
    }
    found.sort(
      (a, b) => (int.tryParse(b.setCode) ?? 0).compareTo(
        int.tryParse(a.setCode) ?? 0,
      ),
    );
    return found;
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[’‘`]'), "'")
      .replaceAll(RegExp(r"[^a-z0-9' ]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  List<LorcanaCard> _byName(String ocrText) {
    final words = _norm(ocrText).split(' ').where((w) => w.length > 2).toSet();
    if (words.isEmpty) return const [];
    final scored = <(LorcanaCard, double)>[];
    for (final c in cards) {
      final nameWords = _norm(c.fullName)
          .split(' ')
          .where((w) => w.length > 2)
          .toList();
      if (nameWords.isEmpty) continue;
      final hits = nameWords.where(words.contains).length;
      if (hits == 0) continue;
      scored.add((c, hits / nameWords.length));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final best = scored.isEmpty ? 0.0 : scored.first.$2;
    return [
      for (final (c, s) in scored)
        if (s >= 0.5 && s >= best - 0.01) c,
    ].take(8).toList();
  }
}
