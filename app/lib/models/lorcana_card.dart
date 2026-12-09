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
  final String? imageSmall;
  final String? imageNormal;
  final String? imageLarge;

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
    this.imageSmall,
    this.imageNormal,
    this.imageLarge,
  });

  /// Nom complet, ex. « Elsa - Snow Queen ».
  String get fullName =>
      version == null || version!.isEmpty ? name : '$name - $version';

  factory LorcanaCard.fromJson(Map<String, dynamic> json) {
    final set = (json['set'] as Map?)?.cast<String, dynamic>() ?? const {};
    final digital = ((json['image_uris'] as Map?)?['digital'] as Map?)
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
      imageSmall: digital['small'] as String?,
      imageNormal: digital['normal'] as String?,
      imageLarge: digital['large'] as String?,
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
