/// Service document model under `businesses/{bizId}/services/{id}`.
class ServiceModel {
  const ServiceModel({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.durationMin,
    this.materialCost = 0,
    this.commissionType = 'percent',
    this.commissionValue = 0,
    this.description = '',
    this.isActive = true,
  });

  final String id;
  final String name;
  final String category;
  final int price;
  final int durationMin;
  final int materialCost;
  final String commissionType;
  final int commissionValue;
  final String description;
  final bool isActive;

  factory ServiceModel.fromMap(String id, Map<String, dynamic> map) {
    final rawRule = map['commissionRule'];
    var cType = 'percent';
    var cValue = 30;
    if (rawRule is Map) {
      cType = (rawRule['type'] as String?) ?? 'percent';
      cValue = (rawRule['value'] as num?)?.toInt() ?? 30;
    }

    return ServiceModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'General',
      price: (map['price'] as num?)?.toInt() ?? 0,
      durationMin: (map['durationMin'] as num?)?.toInt() ?? 30,
      materialCost: (map['materialCost'] as num?)?.toInt() ?? 0,
      commissionType: cType,
      commissionValue: cValue,
      description: (map['description'] as String?) ?? '',
      isActive: (map['isActive'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'category': category,
      'price': price,
      'durationMin': durationMin,
      'materialCost': materialCost,
      'commissionRule': {'type': commissionType, 'value': commissionValue},
      'description': description,
      'isActive': isActive,
    };
  }
}
