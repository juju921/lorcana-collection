import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/deck.dart';

/// Envoie et récupère les decks dans Supabase.
class DeckSync {
  DeckSync(this._client);

  final SupabaseClient _client;

  Future<List<Deck>> fetch() async {
    final rows = await _client.from('decks').select();
    return [
      for (final r in rows)
        Deck.fromJson({
          'id': r['id'],
          'name': r['name'],
          'format': r['format'],
          'cards': r['cards'],
          'updatedAt': r['updated_at'],
        }),
    ];
  }

  Future<void> save(Deck d) => _client.from('decks').upsert({
        'id': d.id,
        'name': d.name,
        'format': d.format.name,
        'cards': d.cards,
        'updated_at': d.updatedAt.toIso8601String(),
      });

  Future<void> delete(String id) => _client.from('decks').delete().eq('id', id);
}

/// Decks, stockés sur l'appareil et synchronisés avec le compte si connecté.
class DeckStore extends ChangeNotifier {
  static const _key = 'decks_v1';

  final Map<String, Deck> _decks = {};
  SharedPreferences? _prefs;
  DeckSync? _sync;
  String? syncError;

  List<Deck> get decks =>
      _decks.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Deck? byId(String id) => _decks[id];

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      for (final e in jsonDecode(raw) as List) {
        final d = Deck.fromJson(e as Map<String, dynamic>);
        _decks[d.id] = d;
      }
    }
    notifyListeners();
  }

  /// À la connexion : le plus récent gagne, deck par deck.
  Future<void> attachSync(DeckSync sync) async {
    _sync = sync;
    try {
      final remote = {for (final d in await sync.fetch()) d.id: d};
      for (final local in _decks.values) {
        final r = remote[local.id];
        if (r == null || local.updatedAt.isAfter(r.updatedAt)) {
          await sync.save(local);
        }
      }
      for (final r in remote.values) {
        final local = _decks[r.id];
        if (local == null || r.updatedAt.isAfter(local.updatedAt)) {
          _decks[r.id] = r;
        }
      }
      syncError = null;
    } catch (e) {
      syncError = 'Synchro des decks impossible : $e';
    }
    _save();
  }

  void detachSync() => _sync = null;

  Deck create(String name, DeckFormat format) {
    final deck = Deck(id: _uuid(), name: name, format: format);
    _decks[deck.id] = deck;
    _changed(deck);
    return deck;
  }

  void update(Deck deck, void Function(Deck d) change) {
    change(deck);
    deck.cards.removeWhere((_, q) => q <= 0);
    deck.touch();
    _changed(deck);
  }

  void setQuantity(Deck deck, String cardId, int quantity) =>
      update(deck, (d) => d.cards[cardId] = quantity);

  void delete(Deck deck) {
    _decks.remove(deck.id);
    _push(() => _sync?.delete(deck.id));
    _save();
  }

  void _changed(Deck deck) {
    _push(() => _sync?.save(deck));
    _save();
  }

  void _push(Future<void>? Function() action) {
    if (_sync == null) return;
    action()?.catchError((Object e) {
      syncError = 'Synchro des decks impossible : $e';
      notifyListeners();
    });
  }

  void _save() {
    _prefs?.setString(
        _key, jsonEncode(_decks.values.map((d) => d.toJson()).toList()));
    notifyListeners();
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }
}
