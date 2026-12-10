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
}
