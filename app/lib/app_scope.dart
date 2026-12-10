import 'package:flutter/widgets.dart';

import 'services/account_service.dart';
import 'services/alert_store.dart';
import 'services/coach_service.dart';
import 'services/collection_store.dart';
import 'services/deck_store.dart';
import 'services/lorcast_api.dart';
import 'services/price_service.dart';

/// Donne accès aux services partout dans l'arbre des widgets.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.api,
    required this.prices,
    required this.collection,
    required this.account,
    required this.decks,
    required this.alerts,
    required this.coach,
    required super.child,
  });

  final LorcastApi api;
  final PriceService prices;
  final CollectionStore collection;
  final AccountService account;
  final DeckStore decks;
  final AlertStore alerts;
  final CoachService coach;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}
