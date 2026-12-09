import 'package:flutter/widgets.dart';

import 'services/collection_store.dart';
import 'services/lorcast_api.dart';
import 'services/price_service.dart';

/// Donne accès aux services partout dans l'arbre des widgets.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.api,
    required this.prices,
    required this.collection,
    required super.child,
  });

  final LorcastApi api;
  final PriceService prices;
  final CollectionStore collection;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}
