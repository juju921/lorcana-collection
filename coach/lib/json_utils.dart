/// Lecture tolérante des réponses JSON : l'API Lorcanahunter n'a pas de
/// schéma figé de notre côté, on essaie donc plusieurs noms de champ.
Object? pick(Object? json, List<String> keys) {
  if (json is! Map) return null;
  for (final k in keys) {
    // Accepte aussi les chemins « a.b ».
    Object? v = json;
    for (final part in k.split('.')) {
      v = v is Map ? v[part] : null;
    }
    if (v != null) return v;
  }
  return null;
}

String? pickString(Object? json, List<String> keys) {
  final v = pick(json, keys);
  if (v == null) return null;
  final s = '$v'.trim();
  return s.isEmpty ? null : s;
}

int? pickInt(Object? json, List<String> keys) {
  final v = pick(json, keys);
  if (v is num) return v.toInt();
  return v == null ? null : int.tryParse('$v');
}

List pickList(Object? json, List<String> keys) {
  final v = pick(json, keys);
  return v is List ? v : const [];
}

/// Liste d'éléments d'une réponse paginée ou non.
List items(Object? json) {
  if (json is List) return json;
  return pickList(json, ['data', 'items', 'results', 'tournaments', 'decklists', 'archetypes', 'decks']);
}
