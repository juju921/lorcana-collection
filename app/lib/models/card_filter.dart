import 'lorcana_card.dart';

enum OwnedFilter { all, owned, missing }

enum CardSort { set, name, priceDesc, priceAsc, cost }

extension CardSortLabel on CardSort {
  String get label => switch (this) {
    CardSort.set => 'Set et numéro',
    CardSort.name => 'Nom',
    CardSort.priceDesc => 'Prix décroissant',
    CardSort.priceAsc => 'Prix croissant',
    CardSort.cost => "Coût d'encre",
  };
}

/// Ordre d'affichage des raretés ; les inconnues passent à la fin.
const rarityOrder = [
  'Common',
  'Uncommon',
  'Rare',
  'Super_rare',
  'Legendary',
  'Epic',
  'Enchanted',
  'Iconic',
  'Promo',
];

String prettyLabel(String raw) => raw.replaceAll('_', ' ');

/// Coût 9 et plus regroupés.
const maxCostBucket = 9;
int costBucket(int cost) => cost >= maxCostBucket ? maxCostBucket : cost;

/// Critères de filtre et de tri du catalogue.
class CardFilter {
  String query = '';
  final Set<String> sets = {};
  final Set<String> inks = {};
  final Set<String> rarities = {};
  final Set<int> costs = {};
  final Set<String> types = {};
  bool? inkwell;
  OwnedFilter owned = OwnedFilter.all;
  CardSort sort = CardSort.set;

  /// Affichage en version foil : reflet sur les cartes, prix foil, tri par
  /// prix foil. Ce n'est pas un filtre (toutes les cartes restent visibles).
  bool foil = false;

  /// Condition supplémentaire (ex. cartes légales dans le format d'un deck).
  bool Function(LorcanaCard card)? extra;

  int get activeCount =>
      sets.length +
      inks.length +
      rarities.length +
      costs.length +
      types.length +
      (inkwell == null ? 0 : 1) +
      (owned == OwnedFilter.all ? 0 : 1);

  void reset() {
    sets.clear();
    inks.clear();
    rarities.clear();
    costs.clear();
    types.clear();
    inkwell = null;
    owned = OwnedFilter.all;
  }

  List<LorcanaCard> apply(
    List<LorcanaCard> cards, {
    required double? Function(String id) priceOf,
    required int Function(String id) quantityOf,
  }) {
    final q = query.trim().toLowerCase();
    final result = cards.where((c) {
      if (extra != null && !extra!(c)) return false;
      if (q.isNotEmpty &&
          !c.fullName.toLowerCase().contains(q) &&
          !(c.text?.toLowerCase().contains(q) ?? false) &&
          !c.classifications.any((k) => k.toLowerCase().contains(q))) {
        return false;
      }
      if (sets.isNotEmpty && !sets.contains(c.setCode)) return false;
      if (inks.isNotEmpty && !c.allInks.any(inks.contains)) return false;
      if (rarities.isNotEmpty && !rarities.contains(c.rarity)) return false;
      if (costs.isNotEmpty &&
          (c.cost == null || !costs.contains(costBucket(c.cost!)))) {
        return false;
      }
      if (types.isNotEmpty && !c.types.any(types.contains)) return false;
      if (inkwell != null && c.inkwell != inkwell) return false;
      final qty = quantityOf(c.id);
      if (owned == OwnedFilter.owned && qty == 0) return false;
      if (owned == OwnedFilter.missing && qty > 0) return false;
      return true;
    }).toList();

    int bySet(LorcanaCard a, LorcanaCard b) {
      final d = (a.setReleasedAt ?? DateTime(0)).compareTo(
        b.setReleasedAt ?? DateTime(0),
      );
      if (d != 0) return d;
      final s = a.setCode.compareTo(b.setCode);
      return s != 0 ? s : a.collectorNumberValue - b.collectorNumberValue;
    }

    switch (sort) {
      case CardSort.set:
        result.sort(bySet);
      case CardSort.name:
        result.sort((a, b) => a.fullName.compareTo(b.fullName));
      case CardSort.cost:
        result.sort((a, b) {
          final d = (a.cost ?? 99) - (b.cost ?? 99);
          return d != 0 ? d : a.fullName.compareTo(b.fullName);
        });
      case CardSort.priceDesc:
      case CardSort.priceAsc:
        final sign = sort == CardSort.priceDesc ? -1 : 1;
        result.sort((a, b) {
          final pa = priceOf(a.id), pb = priceOf(b.id);
          if (pa == null && pb == null) return bySet(a, b);
          if (pa == null) return 1; // sans prix à la fin
          if (pb == null) return -1;
          return sign * pa.compareTo(pb);
        });
    }
    return result;
  }
}
