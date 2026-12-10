import 'package:lorcana_prices/french.dart';
import 'package:test/test.dart';

void main() {
  test('associe par set et numéro', () {
    final index = frenchIndex({
      'cards': [
        {
          'setCode': '1',
          'number': 1,
          'name': 'Ariel',
          'version': 'Sur ses deux jambes',
          'fullText': 'VOIX ENVOLÉE Cette carte...',
        },
        {'setCode': '2', 'number': 5, 'name': 'Sans texte', 'fullText': ''},
        {'name': 'Incomplète'},
      ],
    });
    expect(index[frenchKey('1', '1')]?.version, 'Sur ses deux jambes');
    expect(index[frenchKey('1', '001')]?.name, 'Ariel');
    expect(index[frenchKey('2', '5')]?.text, isNull);
    expect(index.length, 2);
  });

  test('recolle les lignes coupées et garde les capacités séparées', () {
    expect(
      joinWrappedLines(
        "CROQUE… 1 ⬡, Bannissez cet objet — Choisissez\nun personnage et "
        "épuisez-le.\nSANS VOIX Ce personnage ne peut pas être ⟳\npour "
        'chanter des chansons.',
      ),
      'CROQUE… 1 ⬡, Bannissez cet objet — Choisissez un personnage et '
      'épuisez-le.\nSANS VOIX Ce personnage ne peut pas être ⟳ pour '
      'chanter des chansons.',
    );
  });
}
