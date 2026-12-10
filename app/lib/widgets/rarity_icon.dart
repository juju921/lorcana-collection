import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Pictogramme d'une rareté Lorcana, dessiné en vectoriel pour rester net à
/// toutes les tailles.
class RarityIcon extends StatelessWidget {
  const RarityIcon(this.rarity, {super.key, this.size = 16});

  final String rarity;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _RarityPainter(rarity)),
  );
}

class _RarityPainter extends CustomPainter {
  _RarityPainter(this.rarity);

  final String rarity;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height);
    switch (rarity) {
      case 'Common':
        _common(canvas);
      case 'Uncommon':
        _uncommon(canvas);
      case 'Rare':
        _rare(canvas);
      case 'Super_rare':
        _superRare(canvas);
      case 'Legendary':
        _legendary(canvas);
      case 'Epic':
        _epic(canvas);
      case 'Enchanted':
        _enchanted(canvas);
      case 'Iconic':
        _iconic(canvas);
      case 'Promo':
        _promo(canvas);
      default:
        _common(canvas);
    }
    canvas.restore();
  }

  Paint _fill(Color c) => Paint()
    ..color = c
    ..isAntiAlias = true;

  Paint _gradient(Rect r, List<Color> colors, {bool vertical = true}) => Paint()
    ..isAntiAlias = true
    ..shader = LinearGradient(
      begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
      end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
      colors: colors,
    ).createShader(r);

  Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  static const _unit = Rect.fromLTWH(0, 0, 1, 1);

  /// Commune : disque gris coupé par une courbe.
  void _common(Canvas c) {
    final disc = Path()
      ..addOval(Rect.fromCircle(center: const Offset(.5, .5), radius: .46));
    Path circle(double r) =>
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(.08, .08), radius: r));
    final paint = _fill(const Color(0xFFC9CCD3));
    c.drawPath(Path.combine(PathOperation.intersect, disc, circle(.66)), paint);
    c.drawPath(
      Path.combine(PathOperation.difference, disc, circle(.76)),
      paint,
    );
  }

  /// Peu commune : livre ouvert blanc.
  void _uncommon(Canvas c) {
    final paint = _fill(const Color(0xFFF1F2F4));
    final left = Path()
      ..moveTo(.06, .16)
      ..lineTo(.46, .30)
      ..lineTo(.46, .92)
      ..lineTo(.06, .78)
      ..close();
    final right = Path()
      ..moveTo(.94, .16)
      ..lineTo(.54, .30)
      ..lineTo(.54, .92)
      ..lineTo(.94, .78)
      ..close();
    c.drawPath(left, paint);
    c.drawPath(right, paint);
    // Pages du dessus, plus grises.
    final top = _fill(const Color(0xFFB9BDC6));
    c.drawPath(
      Path()
        ..moveTo(.06, .16)
        ..lineTo(.24, .08)
        ..lineTo(.5, .2)
        ..lineTo(.46, .30)
        ..close(),
      top,
    );
    c.drawPath(
      Path()
        ..moveTo(.94, .16)
        ..lineTo(.76, .08)
        ..lineTo(.5, .2)
        ..lineTo(.54, .30)
        ..close(),
      top,
    );
  }

  /// Rare : triangle cuivré, face gauche plus claire.
  void _rare(Canvas c) {
    final tri = Path()
      ..moveTo(.5, .08)
      ..lineTo(.95, .9)
      ..lineTo(.05, .9)
      ..close();
    c.drawPath(
      tri,
      _gradient(_unit, const [Color(0xFFF2A65A), Color(0xFFB4501F)]),
    );
    c.drawPath(
      Path()
        ..moveTo(.5, .08)
        ..lineTo(.05, .9)
        ..lineTo(.5, .9)
        ..close(),
      _fill(const Color(0x33FFFFFF)),
    );
  }

  /// Super rare : losange argenté avec des facettes en éventail.
  void _superRare(Canvas c) {
    final rhombus = Path()
      ..moveTo(.5, .04)
      ..lineTo(.96, .5)
      ..lineTo(.5, .96)
      ..lineTo(.04, .5)
      ..close();
    c.drawPath(
      rhombus,
      _gradient(_unit, const [Color(0xFFF4F6FA), Color(0xFF9AA3B2)]),
    );
    final l = _line(const Color(0xFF5E6675), .035);
    for (final x in [.27, .5, .73]) {
      c.drawLine(const Offset(.5, .93), Offset(x, x == .5 ? .1 : .3), l);
    }
  }

  /// Légendaire : pentagone doré avec des facettes.
  void _legendary(Canvas c) {
    final pts = [
      for (var i = 0; i < 5; i++)
        Offset(
          .5 + .47 * math.cos(-math.pi / 2 + i * 2 * math.pi / 5),
          .54 + .47 * math.sin(-math.pi / 2 + i * 2 * math.pi / 5),
        ),
    ];
    final penta = Path()..addPolygon(pts, true);
    c.drawPath(
      penta,
      _gradient(_unit, const [Color(0xFFFFD36B), Color(0xFFC07A12)]),
    );
    final l = _line(const Color(0xFF7A4A08), .035);
    const bottom = Offset(.5, .98);
    c.drawLine(bottom, pts[0], l);
    c.drawLine(bottom, Offset.lerp(pts[0], pts[1], .5)!, l);
    c.drawLine(bottom, Offset.lerp(pts[0], pts[4], .5)!, l);
  }

  /// Épique : gemme aux reflets pastel.
  void _epic(Canvas c) {
    final gem = Path()
      ..moveTo(.2, .12)
      ..lineTo(.8, .12)
      ..lineTo(.96, .4)
      ..lineTo(.5, .94)
      ..lineTo(.04, .4)
      ..close();
    c.drawPath(
      gem,
      Paint()
        ..isAntiAlias = true
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFFB3C7),
            Color(0xFFFFE29A),
            Color(0xFFA8F0D1),
            Color(0xFF9CC9FF),
            Color(0xFFD7B4FF),
            Color(0xFFFFB3C7),
          ],
        ).createShader(_unit),
    );
    final l = _line(const Color(0x99FFFFFF), .035);
    c.drawLine(const Offset(.04, .4), const Offset(.96, .4), l);
    c.drawLine(const Offset(.35, .4), const Offset(.5, .94), l);
    c.drawLine(const Offset(.65, .4), const Offset(.5, .94), l);
  }

  /// Enchantée : hexagone arc-en-ciel, centre sombre.
  void _enchanted(Canvas c) {
    Path hex(double r) => Path()
      ..addPolygon([
        for (var i = 0; i < 6; i++)
          Offset(
            .5 + r * math.cos(math.pi / 6 + i * math.pi / 3),
            .5 + r * math.sin(math.pi / 6 + i * math.pi / 3),
          ),
      ], true);
    c.drawPath(
      hex(.48),
      Paint()
        ..isAntiAlias = true
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFF5E7E),
            Color(0xFFFFB347),
            Color(0xFFFFF06B),
            Color(0xFF5CE08A),
            Color(0xFF4FC3FF),
            Color(0xFF9B6BFF),
            Color(0xFFFF5E7E),
          ],
        ).createShader(_unit),
    );
    c.drawPath(hex(.22), _fill(const Color(0xFF1C1F3A)));
  }

  /// Iconique : anneau irisé.
  void _iconic(Canvas c) {
    c.drawCircle(
      const Offset(.5, .5),
      .36,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = .2
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFF6B8B),
            Color(0xFFFFD56B),
            Color(0xFF6BFFB8),
            Color(0xFF6BB5FF),
            Color(0xFFC56BFF),
            Color(0xFFFF6B8B),
          ],
        ).createShader(_unit),
    );
    c.drawCircle(
      const Offset(.5, .5),
      .26,
      _line(const Color(0xCCFFFFFF), .04),
    );
  }

  /// Promo : deux flèches dorées en contour, l'une sur l'autre.
  void _promo(Canvas c) {
    final l = _line(const Color(0xFFE2B04A), .07);
    for (final dx in [0.0, .3]) {
      c.drawPath(
        Path()
          ..moveTo(.06 + dx, .16)
          ..lineTo(.34 + dx, .16)
          ..lineTo(.62 + dx, .5)
          ..lineTo(.34 + dx, .84)
          ..lineTo(.06 + dx, .84)
          ..lineTo(.3 + dx, .5)
          ..close(),
        l,
      );
    }
  }

  @override
  bool shouldRepaint(_RarityPainter old) => old.rarity != rarity;
}
