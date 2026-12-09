/// Alerte de hausse de prix sur une carte : on prévient quand le prix
/// tendance dépasse [basePrice] de [percent] %.
class PriceAlert {
  PriceAlert({
    required this.cardId,
    required this.basePrice,
    this.percent = 20,
    this.foil = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String cardId;
  final bool foil;

  /// Prix au moment où l'alerte a été posée (ou remise à zéro).
  final double basePrice;
  final int percent;
  final DateTime createdAt;

  double get targetPrice => basePrice * (1 + percent / 100);

  PriceAlert copyWith({double? basePrice, int? percent, bool? foil}) =>
      PriceAlert(
        cardId: cardId,
        basePrice: basePrice ?? this.basePrice,
        percent: percent ?? this.percent,
        foil: foil ?? this.foil,
      );

  Map<String, dynamic> toJson() => {
    'cardId': cardId,
    'foil': foil,
    'basePrice': basePrice,
    'percent': percent,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PriceAlert.fromJson(Map<String, dynamic> j) => PriceAlert(
    cardId: j['cardId'] as String,
    foil: j['foil'] as bool? ?? false,
    basePrice: (j['basePrice'] as num).toDouble(),
    percent: (j['percent'] as num?)?.toInt() ?? 20,
    createdAt: DateTime.tryParse('${j['createdAt']}'),
  );
}

/// Une alerte déclenchée : le prix actuel a atteint le seuil.
class TriggeredAlert {
  const TriggeredAlert(this.alert, this.currentPrice);

  final PriceAlert alert;
  final double currentPrice;

  double get change => (currentPrice - alert.basePrice) / alert.basePrice;
}

/// Alertes dont le seuil est atteint, la plus forte hausse en premier.
List<TriggeredAlert> triggeredAlerts(
  Iterable<PriceAlert> alerts,
  double? Function(String cardId, {required bool foil}) priceOf,
) {
  final out = <TriggeredAlert>[];
  for (final a in alerts) {
    final now = priceOf(a.cardId, foil: a.foil);
    if (now == null || a.basePrice <= 0) continue;
    if (now >= a.targetPrice) out.add(TriggeredAlert(a, now));
  }
  out.sort((x, y) => y.change.compareTo(x.change));
  return out;
}
