enum CardCondition { mint, nearMint, excellent, good, played }

extension CardConditionLabel on CardCondition {
  String get label => switch (this) {
        CardCondition.mint => 'Mint',
        CardCondition.nearMint => 'Near Mint',
        CardCondition.excellent => 'Excellent',
        CardCondition.good => 'Good',
        CardCondition.played => 'Played',
      };
}

/// Une ligne de la collection : une carte, en normal ou foil, dans un état donné.
class CollectionEntry {
  final String cardId;
  final bool foil;
  final CardCondition condition;
  final String language;
  int quantity;

  CollectionEntry({
    required this.cardId,
    this.foil = false,
    this.condition = CardCondition.nearMint,
    this.language = 'FR',
    this.quantity = 1,
  });

  String get key => '$cardId|$foil|${condition.name}|$language';

  Map<String, dynamic> toJson() => {
        'cardId': cardId,
        'foil': foil,
        'condition': condition.name,
        'language': language,
        'quantity': quantity,
      };

  factory CollectionEntry.fromJson(Map<String, dynamic> j) => CollectionEntry(
        cardId: j['cardId'] as String,
        foil: j['foil'] as bool? ?? false,
        condition: CardCondition.values.firstWhere(
          (c) => c.name == j['condition'],
          orElse: () => CardCondition.nearMint,
        ),
        language: j['language'] as String? ?? 'FR',
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
      );
}

/// Un souhait : une carte voulue, avec un prix cible optionnel pour l'alerte.
class WishlistEntry {
  final String cardId;
  double? targetPrice;

  WishlistEntry({required this.cardId, this.targetPrice});

  Map<String, dynamic> toJson() => {'cardId': cardId, 'targetPrice': targetPrice};

  factory WishlistEntry.fromJson(Map<String, dynamic> j) => WishlistEntry(
        cardId: j['cardId'] as String,
        targetPrice: (j['targetPrice'] as num?)?.toDouble(),
      );
}
