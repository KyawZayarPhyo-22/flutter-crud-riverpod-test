class ProductModel {
  const ProductModel({
    required this.id,
    required this.productName,
    required this.productCode,
    required this.stock,
    required this.price,
    required this.createdAt,
    required this.updatedAt,
    required this.delFlag,
  });

  final String id;
  final String productName;
  final String productCode;
  final int stock;
  final double price;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool delFlag;

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: '${json['id'] ?? ''}',
      productName: '${json['productName'] ?? ''}',
      productCode: '${json['productCode'] ?? ''}',
      stock: _asInt(json['stock']),
      price: _asDouble(json['price']),
      createdAt: DateTime.tryParse('${json['createdAt'] ?? ''}'),
      updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}'),
      delFlag: json['delFlag'] == true || json['delFlag'] == 'true',
    );
  }

  Map<String, dynamic> toJson() => {
    'productName': productName,
    'productCode': productCode,
    'stock': stock,
    'price': price,
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
    'delFlag': delFlag,
  };

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }
}
