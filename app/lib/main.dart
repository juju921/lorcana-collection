import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'screens/home_shell.dart';
import 'services/collection_store.dart';
import 'services/lorcast_api.dart';
import 'services/price_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final collection = CollectionStore();
  final prices = PriceService();
  await collection.load();
  prices.load();
  runApp(LorcanaApp(
    api: LorcastApi(),
    prices: prices,
    collection: collection,
  ));
}

class LorcanaApp extends StatelessWidget {
  const LorcanaApp({
    super.key,
    required this.api,
    required this.prices,
    required this.collection,
  });

  final LorcastApi api;
  final PriceService prices;
  final CollectionStore collection;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      api: api,
      prices: prices,
      collection: collection,
      child: MaterialApp(
        title: 'Lorcana Collection',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
