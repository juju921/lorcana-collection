import 'package:flutter_test/flutter_test.dart';
import 'package:lorcana_collection/models/collection_entry.dart';
import 'package:lorcana_collection/services/collection_store.dart';
import 'package:lorcana_collection/services/collection_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSync implements CollectionSync {
  final remote = <String, CollectionEntry>{};
  final wishes = <String, WishlistEntry>{};

  @override
  Future<List<CollectionEntry>> fetchCollection() async => remote.values.toList();
  @override
  Future<List<WishlistEntry>> fetchWishlist() async => wishes.values.toList();
  @override
  Future<void> saveEntry(CollectionEntry e) async {
    if (e.quantity <= 0) {
      remote.remove(e.key);
    } else {
      remote[e.key] = CollectionEntry.fromJson(e.toJson());
    }
  }
  @override
  Future<void> saveWish(WishlistEntry w) async => wishes[w.cardId] = w;
  @override
  Future<void> deleteWish(String cardId) async => wishes.remove(cardId);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('à la connexion, fusionne appareil et compte puis synchronise', () async {
    final store = CollectionStore();
    await store.load();
    store.add(CollectionEntry(cardId: 'local', quantity: 2));

    final sync = FakeSync();
    sync.remote['remote|false|nearMint|FR'] =
        CollectionEntry(cardId: 'remote', quantity: 1);
    await store.attachSync(sync);

    expect(store.totalCards, 3);
    expect(sync.remote.keys, containsAll(['local|false|nearMint|FR']));

    store.add(CollectionEntry(cardId: 'remote'));
    await Future<void>.delayed(Duration.zero);
    expect(sync.remote['remote|false|nearMint|FR']!.quantity, 2);

    store.toggleWish('wish');
    await Future<void>.delayed(Duration.zero);
    expect(sync.wishes.keys, ['wish']);
  });
}
