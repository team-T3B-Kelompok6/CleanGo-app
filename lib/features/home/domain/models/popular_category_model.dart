/// A service category ranked by how many bookings it received.
class PopularCategoryModel {
  const PopularCategoryModel({
    required this.id,
    required this.name,
    required this.serviceId,
    this.iconUrl,
    this.orderCount = 0,
    this.serviceCount = 0,
  });

  final String id;
  final String name;

  /// First active service exposed by older catalogue APIs.
  final String? serviceId;
  final String? iconUrl;
  final int orderCount;
  final int serviceCount;

  factory PopularCategoryModel.fromJson(Map<String, dynamic> json) {
    return PopularCategoryModel(
      id: '${json['id'] ?? ''}',
      name: json['name'] as String? ?? '',
      serviceId: json['firstServiceId']?.toString(),
      iconUrl: json['iconUrl'] as String?,
      orderCount: (json['orderCount'] as num?)?.toInt() ?? 0,
      serviceCount: (json['serviceCount'] as num?)?.toInt() ?? 0,
    );
  }
}
