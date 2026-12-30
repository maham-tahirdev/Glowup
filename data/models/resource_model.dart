/// Chair or room resource under `businesses/{bizId}/resources/{id}`.
class ResourceModel {
  const ResourceModel({
    required this.id,
    required this.name,
    required this.type,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String type;
  final bool isActive;

  factory ResourceModel.fromMap(String id, Map<String, dynamic> map) {
    return ResourceModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      type: (map['type'] as String?) ?? 'chair',
      isActive: (map['isActive'] as bool?) ?? true,
    );
  }
}
