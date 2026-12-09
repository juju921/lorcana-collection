import 'card_price.dart';

/// Variation du prix tendance d'une carte par rapport à sa moyenne sur 30 jours.
class PriceMove {
  final String cardId;
  final double price;
  final double change; // 0.12 = +12 %

  const PriceMove(this.cardId, this.price, this.change);
}

/// Cartes dont le prix a le plus bougé. On ignore les cartes sous [minPrice]
/// (prix du jour et moyenne) pour ne pas remonter des variations de
/// quelques centimes.
({List<PriceMove> up, List<PriceMove> down}) marketMovers(
  Map<String, CardPrice> prices, {
  double minPrice = 2,
  int count = 10,
}) {
  final moves = <PriceMove>[];
  prices.forEach((id, p) {
    final now = p.trend;
    final ref = p.avg30;
    // La moyenne doit aussi dépasser [minPrice] : une carte passée de 0,50 € à
    // 2,50 € afficherait sinon +400 % pour presque rien.
    if (now == null || ref == null || now < minPrice || ref < minPrice) return;
    final change = (now - ref) / ref;
    if (change.abs() < 0.01) return;
    moves.add(PriceMove(id, now, change));
  });
  moves.sort((a, b) => b.change.compareTo(a.change));
  final up = moves.where((m) => m.change > 0).take(count).toList();
  final down = moves.reversed.where((m) => m.change < 0).take(count).toList();
  return (up: up, down: down);
}
