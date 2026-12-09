/// Prix Cardmarket du jour, en euros, pour une carte.
class CardPrice {
  final double? trend;
  final double? low;
  final double? avg1;
  final double? avg7;
  final double? avg30;
  final double? trendFoil;
  final double? lowFoil;
  final int? cardmarketId;

  const CardPrice({
    this.trend,
    this.low,
    this.avg1,
    this.avg7,
    this.avg30,
    this.trendFoil,
    this.lowFoil,
    this.cardmarketId,
  });

  static double? _d(Object? v) => (v as num?)?.toDouble();

  factory CardPrice.fromJson(Map<String, dynamic> j) => CardPrice(
        trend: _d(j['trend']),
        low: _d(j['low']),
        avg1: _d(j['avg1']),
        avg7: _d(j['avg7']),
        avg30: _d(j['avg30']),
        trendFoil: _d(j['trendFoil']),
        lowFoil: _d(j['lowFoil']),
        cardmarketId: (j['cardmarketId'] as num?)?.toInt(),
      );

  double? priceFor({required bool foil}) => foil ? (trendFoil ?? trend) : trend;
}

class PricePoint {
  final DateTime date;
  final double trend;
  final double? trendFoil;
  const PricePoint(this.date, this.trend, [this.trendFoil]);
}
