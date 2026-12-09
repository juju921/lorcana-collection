import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'screens/home_shell.dart';
import 'services/account_service.dart';
import 'services/collection_store.dart';
import 'services/collection_sync.dart';
import 'services/lorcast_api.dart';
import 'services/price_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AccountService.initialize();
  final collection = CollectionStore();
  final prices = PriceService();
  final account = AccountService()..listen();
  await collection.load();
  prices.load();

  // Branche ou débranche la synchro quand l'utilisateur se connecte.
  var syncedUser = '';
  void onAccountChange() {
    final id = account.user?.id ?? '';
    if (id == syncedUser) return;
    syncedUser = id;
    if (id.isEmpty) {
      collection.detachSync();
    } else {
      collection.attachSync(CollectionSync(account.client!));
    }
  }

  account.addListener(onAccountChange);
  onAccountChange();

  runApp(LorcanaApp(
    api: LorcastApi(),
    prices: prices,
    collection: collection,
    account: account,
  ));
}

class LorcanaApp extends StatelessWidget {
  const LorcanaApp({
    super.key,
    required this.api,
    required this.prices,
    required this.collection,
    required this.account,
  });

  final LorcastApi api;
  final PriceService prices;
  final CollectionStore collection;
  final AccountService account;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      api: api,
      prices: prices,
      collection: collection,
      account: account,
      child: MaterialApp(
        title: 'Lorcana Collection',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
