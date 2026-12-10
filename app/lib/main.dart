import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'screens/home_shell.dart';
import 'services/account_service.dart';
import 'services/alert_store.dart';
import 'services/coach_service.dart';
import 'services/collection_store.dart';
import 'services/collection_sync.dart';
import 'services/deck_store.dart';
import 'services/lorcast_api.dart';
import 'services/price_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AccountService.initialize();
  final collection = CollectionStore();
  final prices = PriceService();
  final account = AccountService()..listen();
  final decks = DeckStore();
  final alerts = AlertStore();
  await collection.load();
  await decks.load();
  await alerts.load();
  prices.load();

  // Branche ou débranche la synchro quand l'utilisateur se connecte.
  var syncedUser = '';
  void onAccountChange() {
    final id = account.user?.id ?? '';
    if (id == syncedUser) return;
    syncedUser = id;
    if (id.isEmpty) {
      collection.detachSync();
      decks.detachSync();
    } else {
      collection.attachSync(CollectionSync(account.client!));
      decks.attachSync(DeckSync(account.client!));
    }
  }

  account.addListener(onAccountChange);
  onAccountChange();

  runApp(
    LorcanaApp(
      api: LorcastApi(),
      prices: prices,
      collection: collection,
      account: account,
      decks: decks,
      alerts: alerts,
      coach: CoachService(),
    ),
  );
}

class LorcanaApp extends StatelessWidget {
  const LorcanaApp({
    super.key,
    required this.api,
    required this.prices,
    required this.collection,
    required this.account,
    required this.decks,
    required this.alerts,
    required this.coach,
  });

  final LorcastApi api;
  final PriceService prices;
  final CollectionStore collection;
  final AccountService account;
  final DeckStore decks;
  final AlertStore alerts;
  final CoachService coach;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      api: api,
      prices: prices,
      collection: collection,
      account: account,
      decks: decks,
      alerts: alerts,
      coach: coach,
      child: MaterialApp(
        title: 'Lorcana Collection',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
