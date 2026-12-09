/// Associe les produits Cardmarket aux cartes Lorcast.
///
/// Les deux sources n'ont pas d'identifiant commun. On compare donc les noms
/// (« Elsa - Snow Queen »), puis on départage les réimpressions grâce au set :
/// les correspondances sans ambiguïté servent à apprendre quel `idExpansion`
/// Cardmarket correspond à quel set Lorcast.
library;

class CmProduct {
  final int idProduct;
  final String name;
  final int? idExpansion;
  const CmProduct(this.idProduct, this.name, this.idExpansion);
}

class LcCard {
  final String id;
  final String fullName;
  final String setCode;
  final int collectorNumber;
  const LcCard(this.id, this.fullName, this.setCode, this.collectorNumber);
}

String normalize(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'\(v\.\s*\d+\)'), '') // variantes « (V.1) »
    .replaceAll(RegExp(r'[’‘`]'), "'")
    .replaceAll(RegExp(r'[^a-z0-9\x27]+'), ' ')
    .trim();

/// Renvoie lorcastId -> idProduct.
Map<String, int> matchProducts(List<CmProduct> products, List<LcCard> cards) {
  final cmByName = <String, List<CmProduct>>{};
  for (final p in products) {
    cmByName.putIfAbsent(normalize(p.name), () => []).add(p);
  }
  final lcByName = <String, List<LcCard>>{};
  for (final c in cards) {
    lcByName.putIfAbsent(normalize(c.fullName), () => []).add(c);
  }

  final result = <String, int>{};
  final votes = <int, Map<String, int>>{}; // idExpansion -> setCode -> votes

  // 1. Noms uniques des deux côtés.
  for (final entry in lcByName.entries) {
    final cm = cmByName[entry.key];
    if (cm == null || cm.length != 1 || entry.value.length != 1) continue;
    final card = entry.value.first;
    result[card.id] = cm.first.idProduct;
    final exp = cm.first.idExpansion;
    if (exp != null) {
      final v = votes.putIfAbsent(exp, () => {});
      v[card.setCode] = (v[card.setCode] ?? 0) + 1;
    }
  }

  final expToSet = <int, String>{
    for (final e in votes.entries)
      e.key: (e.value.entries.toList()..sort((a, b) => b.value - a.value))
          .first
          .key,
  };

  // 2. Réimpressions et versions (enchantées, etc.) : on regroupe par set,
  // puis on aligne dans l'ordre (idProduct croissant / numéro croissant).
  for (final entry in lcByName.entries) {
    final cm = cmByName[entry.key];
    if (cm == null || (cm.length == 1 && entry.value.length == 1)) continue;
    final lcBySet = <String, List<LcCard>>{};
    for (final c in entry.value) {
      lcBySet.putIfAbsent(c.setCode, () => []).add(c);
    }
    final cmBySet = <String, List<CmProduct>>{};
    for (final p in cm) {
      final set = expToSet[p.idExpansion];
      if (set != null) cmBySet.putIfAbsent(set, () => []).add(p);
    }
    for (final set in lcBySet.keys) {
      final lc = lcBySet[set]!
        ..sort((a, b) => a.collectorNumber - b.collectorNumber);
      final ps = (cmBySet[set] ?? [])
        ..sort((a, b) => a.idProduct - b.idProduct);
      for (var i = 0; i < lc.length && i < ps.length; i++) {
        result[lc[i].id] = ps[i].idProduct;
      }
    }
  }
  return result;
}
