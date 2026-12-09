import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/collection_entry.dart';

/// Collection et wishlist, stockées sur l'appareil.
/// La synchronisation entre appareils (comptes) viendra dans une étape suivante.
class CollectionStore extends ChangeNotifier {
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

  void add(CollectionEntry entry) {
    final existing = _entries[entry.key];
    if (existing != null) {
      existing.quantity += entry.quantity;
    } else {
      _entries[entry.key] = entry;
    }
    _save();
  }

  void changeQuantity(CollectionEntry entry, int delta) {
    final existing = _entries[entry.key];
    if (existing == null) return;
    existing.quantity += delta;
    if (existing.quantity <= 0) _entries.remove(entry.key);
    _save();
  }

  void toggleWish(String cardId) {
    if (_wishlist.remove(cardId) == null) {
      _wishlist[cardId] = WishlistEntry(cardId: cardId);
    }
    _save();
  }

  void setTargetPrice(String cardId, double? price) {
    final wish = _wishlist[cardId];
    if (wish == null) return;
    wish.targetPrice = price;
    _save();
  }

  void _save() {
    _prefs?.setString(_collectionKey,
        jsonEncode(_entries.values.map((e) => e.toJson()).toList()));
    _prefs?.setString(_wishlistKey,
        jsonEncode(_wishlist.values.map((e) => e.toJson()).toList()));
    notifyListeners();
  }
}
