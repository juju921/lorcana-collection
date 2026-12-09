import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/collection_entry.dart';

/// Envoie et récupère la collection et la wishlist dans Supabase.
class CollectionSync {
  CollectionSync(this._client);

  final SupabaseClient _client;

  static Map<String, Object> _entryKey(CollectionEntry e) => {
        'card_id': e.cardId,
        'foil': e.foil,
        'condition': e.condition.name,
        'language': e.language,
      };

  Future<List<CollectionEntry>> fetchCollection() async {
    final rows = await _client.from('collection_entries').select();
    return [
      for (final r in rows)
        CollectionEntry.fromJson({
          'cardId': r['card_id'],
          'foil': r['foil'],
          'condition': r['condition'],
          'language': r['language'],
          'quantity': r['quantity'],
        }),
    ];
  }

  Future<List<WishlistEntry>> fetchWishlist() async {
    final rows = await _client.from('wishlist_entries').select();
    return [
      for (final r in rows)
        WishlistEntry(
          cardId: r['card_id'] as String,
          targetPrice: (r['target_price'] as num?)?.toDouble(),
        ),
    ];
  }

  Future<void> saveEntry(CollectionEntry e) async {
    if (e.quantity <= 0) {
      await _client.from('collection_entries').delete().match(_entryKey(e));
      return;
    }
    await _client.from('collection_entries').upsert(
      {..._entryKey(e), 'quantity': e.quantity, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      onConflict: 'user_id,card_id,foil,condition,language',
    );
  }

  Future<void> saveWish(WishlistEntry w) => _client.from('wishlist_entries').upsert(
        {'card_id': w.cardId, 'target_price': w.targetPrice, 'updated_at': DateTime.now().toUtc().toIso8601String()},
        onConflict: 'user_id,card_id',
      );

  Future<void> deleteWish(String cardId) =>
      _client.from('wishlist_entries').delete().eq('card_id', cardId);
}
