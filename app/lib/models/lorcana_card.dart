/// Une carte Lorcana, telle que renvoyée par l'API Lorcast (https://lorcast.com).
class LorcanaCard {
  final String id;
  final String name;
  final String? version;
  final String setCode;
  final String setName;
  final String collectorNumber;
  final String rarity;
  final String? ink;
  final int? cost;
  final bool inkwell;
  final List<String> types;
  final String? text;

  /// Force, volonté et lore (personnages), s'ils existent.
  final int? strength;
  final int? willpower;
  final int? lore;

  /// Nom, version et texte d'effet en français (LorcanaJSON), s'ils existent.
  final String? nameFr;
  final String? versionFr;
  final String? textFr;
  final String? imageSmall;
  final String? imageNormal;
  final String? imageLarge;
  final List<String> inks;
  final List<String> classifications;
  final DateTime? setReleasedAt;

  /// Légalité par format telle que fournie par Lorcast (ex. core: legal).
  final Map<String, String> legalities;

  const LorcanaCard({
    required this.id,
    required this.name,
    this.version,
    required this.setCode,
    required this.setName,
    required this.collectorNumber,
    required this.rarity,
    this.ink,
    this.cost,
    this.inkwell = false,
    this.types = const [],
    this.text,
    this.strength,
    this.willpower,
    this.lore,
    this.nameFr,
    this.versionFr,
    this.textFr,
    this.imageSmall,
    this.imageNormal,
    this.imageLarge,
    this.inks = const [],
    this.classifications = const [],
    this.setReleasedAt,
    this.legalities = const {},
  });

  int get collectorNumberValue =>
      int.tryParse(collectorNumber.replaceAll(RegExp(r'\D'), '')) ?? 0;

  /// Encres de la carte (deux pour les cartes bicolores).
  List<String> get allInks => inks.isNotEmpty ? inks : [?ink];

  /// Nom complet, ex. « Elsa - Snow Queen ».
  String get fullName =>
      version == null || version!.isEmpty ? name : '$name - $version';

  /// Nom complet en français quand on l'a, sinon en anglais.
  String? get fullNameFr {
    if (nameFr == null || nameFr!.isEmpty) return null;
    final v = versionFr;
    return v == null || v.isEmpty ? nameFr : '$nameFr - $v';
  }

  /// Version compacte au format Lorcast, pour la copie hors ligne.
  Map<String, dynamic> toCacheJson() => {
        'id': id,
        'name': name,
        'version': ?version,
        'set': {'code': setCode, 'name': setName},
        'collector_number': collectorNumber,
        'rarity': rarity,
        'ink': ?ink,
        'cost': ?cost,
        'inkwell': inkwell,
        if (types.isNotEmpty) 'type': types,
        'text': ?text,
        'strength': ?strength,
        'willpower': ?willpower,
        'lore': ?lore,
        'name_fr': ?nameFr,
        'version_fr': ?versionFr,
        'text_fr': ?textFr,
        if (imageSmall != null || imageNormal != null)
          'image_uris': {
            'digital': {'small': ?imageSmall, 'normal': ?imageNormal, 'large': ?imageLarge},
          },
        if (inks.isNotEmpty) 'inks': inks,
        if (classifications.isNotEmpty) 'classifications': classifications,
        if (setReleasedAt != null) 'set_released_at': setReleasedAt!.toIso8601String(),
        if (legalities.isNotEmpty) 'legalities': legalities,
      };

  factory LorcanaCard.fromJson(Map<String, dynamic> json) {
    final set = (json['set'] as Map?)?.cast<String, dynamic>() ?? const {};
    final digital =
        ((json['image_uris'] as Map?)?['digital'] as Map?)
            ?.cast<String, dynamic>() ??
        const {};
    return LorcanaCard(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      version: json['version'] as String?,
      setCode: '${set['code'] ?? ''}',
      setName: set['name'] as String? ?? '',
      collectorNumber: '${json['collector_number'] ?? ''}',
      rarity: json['rarity'] as String? ?? '',
      ink: json['ink'] as String?,
      cost: (json['cost'] as num?)?.toInt(),
      inkwell: json['inkwell'] as bool? ?? false,
      types: ((json['type'] as List?) ?? const []).map((e) => '$e').toList(),
      text: json['text'] as String?,
      strength: (json['strength'] as num?)?.toInt(),
      willpower: (json['willpower'] as num?)?.toInt(),
      lore: (json['lore'] as num?)?.toInt(),
      nameFr: json['name_fr'] as String?,
      versionFr: json['version_fr'] as String?,
      textFr: json['text_fr'] as String?,
      imageSmall: digital['small'] as String?,
      imageNormal: digital['normal'] as String?,
      imageLarge: digital['large'] as String?,
      inks: ((json['inks'] as List?) ?? const []).map((e) => '$e').toList(),
      classifications: ((json['classifications'] as List?) ?? const [])
          .map((e) => '$e')
          .toList(),
      setReleasedAt: DateTime.tryParse('${json['set_released_at']}'),
      legalities: ((json['legalities'] as Map?) ?? const {}).map(
        (k, v) => MapEntry('$k', '$v'),
      ),
    );
  }
}

class LorcanaSet {
  final String code;
  final String name;
  final DateTime? releasedAt;

  const LorcanaSet({required this.code, required this.name, this.releasedAt});

  factory LorcanaSet.fromJson(Map<String, dynamic> json) => LorcanaSet(
    code: '${json['code']}',
    name: json['name'] as String? ?? '',
    releasedAt: DateTime.tryParse('${json['released_at']}'),
  );
}
