import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/collection_entry.dart';
import 'collection_sync.dart';

/// Collection et wishlist, stockées sur l'appareil et, si l'utilisateur est
/// connecté, synchronisées avec son compte.
class CollectionStore extends ChangeNotifier {
  CollectionSync? _sync;
  String? syncError;
  bool syncing = false;

  static const _collectionKey = 'collection_v1';
  static const _wishlistKey = 'wishlist_v1';

  final Map<String, CollectionEntry> _entries = {};
  final Map<String, WishlistEntry> _wishlist = {};
  SharedPreferences? _prefs;

  List<CollectionEntry> get entries => _entries.values.toList();
  List<WishlistEntry> get wishlist => _wishlist.values.toList();

  int get totalCards => _entries.values.fold(0, (s, e) => s + e.quantity);

  int quantityOf(String cardId) => _entries.values
      .where((e) => e.cardId == cardId)
      .fold(0, (s, e) => s + e.quantity);

  int quantityOfKind(String cardId, {required bool foil}) => _entries.values
      .where((e) => e.cardId == cardId && e.foil == foil)
      .fold(0, (s, e) => s + e.quantity);

  /// Ajout ou retrait rapide d'un exemplaire (état Near Mint, langue FR par
  /// défaut). Pour retirer, on prend d'abord cette ligne, sinon une autre.
  void adjustQuick(String cardId, {required bool foil, required int delta}) {
    if (delta > 0) {
      add(CollectionEntry(cardId: cardId, foil: foil, quantity: delta));
      return;
    }
    final kind = _entries.values
        .where((e) => e.cardId == cardId && e.foil == foil)
        .toList();
    if (kind.isEmpty) return;
    final defaultKey = CollectionEntry(cardId: cardId, foil: foil).key;
    final target = kind.firstWhere((e) => e.key == defaultKey,
        orElse: () => kind.first);
    changeQuantity(target, delta);
  }

  bool isWished(String cardId) => _wishlist.containsKey(cardId);
  WishlistEntry? wishOf(String cardId) => _wishlist[cardId];

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final rawCollection = _prefs!.getString(_collectionKey);
    if (rawCollection != null) {
      for (final e in (jsonDecode(rawCollection) as List)) {
        final entry = CollectionEntry.fromJson(e as Map<String, dynamic>);
        _entries[entry.key] = entry;
      }
    }
    final rawWishlist = _prefs!.getString(_wishlistKey);
    if (rawWishlist != null) {
      for (final e in (jsonDecode(rawWishlist) as List)) {
        final wish = WishlistEntry.fromJson(e as Map<String, dynamic>);
        _wishlist[wish.cardId] = wish;
      }
    }
    notifyListeners();
  }

  /// Branche la synchro après connexion : envoie ce qui n'existe que sur
  /// l'appareil, puis récupère le contenu du compte (le compte fait foi).
  Future<void> attachSync(CollectionSync sync) async {
    _sync = sync;
    syncing = true;
    notifyListeners();
    try {
      final remote = await sync.fetchCollection();
      final remoteKeys = remote.map((e) => e.key).toSet();
      for (final local in _entries.values) {
        if (!remoteKeys.contains(local.key)) await sync.saveEntry(local);
      }
      final remoteWishes = await sync.fetchWishlist();
      final remoteWishIds = remoteWishes.map((w) => w.cardId).toSet();
      for (final wish in _wishlist.values) {
        if (!remoteWishIds.contains(wish.cardId)) await sync.saveWish(wish);
      }
      for (final e in remote) {
        _entries[e.key] = e;
      }
      for (final w in remoteWishes) {
        _wishlist[w.cardId] = w;
      }
      syncError = null;
    } catch (e) {
      syncError = 'Synchro impossible : $e';
    }
    syncing = false;
    _save();
  }

  void detachSync() {
    _sync = null;
    notifyListeners();
  }

  void add(CollectionEntry entry) {
    final existing = _entries[entry.key];
    if (existing != null) {
      existing.quantity += entry.quantity;
    } else {
      _entries[entry.key] = entry;
    }
    _push(() => _sync?.saveEntry(_entries[entry.key]!));
    _save();
  }

  void changeQuantity(CollectionEntry entry, int delta) {
    final existing = _entries[entry.key];
    if (existing == null) return;
    existing.quantity += delta;
    if (existing.quantity <= 0) _entries.remove(entry.key);
    _push(() => _sync?.saveEntry(existing));
    _save();
  }

  void toggleWish(String cardId) {
    if (_wishlist.remove(cardId) == null) {
      final wish = _wishlist[cardId] = WishlistEntry(cardId: cardId);
      _push(() => _sync?.saveWish(wish));
    } else {
      _push(() => _sync?.deleteWish(cardId));
    }
    _save();
  }

  void setTargetPrice(String cardId, double? price) {
    final wish = _wishlist[cardId];
    if (wish == null) return;
    wish.targetPrice = price;
    _push(() => _sync?.saveWish(wish));
    _save();
  }

  void _push(Future<void>? Function() action) {
    if (_sync == null) return;
    action()?.catchError((Object e) {
      syncError = 'Synchro impossible : $e';
      notifyListeners();
    });
  }

  void _save() {
    _prefs?.setString(_collectionKey,
        jsonEncode(_entries.values.map((e) => e.toJson()).toList()));
    _prefs?.setString(_wishlistKey,
        jsonEncode(_wishlist.values.map((e) => e.toJson()).toList()));
    notifyListeners();
  }
}
