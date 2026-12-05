class ShopProfile {
  const ShopProfile({
    required this.name,
    required this.owner,
    required this.pinSalt,
    required this.pinHash,
    this.phone = '',
    this.address = '',
    this.email = '',
    this.gstin = '',
    this.logoBase64 = '',
  });
  final String name;
  final String owner;
  final String pinSalt;
  final String pinHash;
  final String phone;
  final String address;
  final String email;
  final String gstin;
  final String logoBase64;

  Map<String, Object?> toJson() => {
    'name': name,
    'owner': owner,
    'pinSalt': pinSalt,
    'pinHash': pinHash,
    'phone': phone,
    'address': address,
    'email': email,
    'gstin': gstin,
    'logoBase64': logoBase64,
  };
  factory ShopProfile.fromJson(Map<String, dynamic> json) => ShopProfile(
    name: json['name'] as String? ?? 'Hardware Shop',
    owner: json['owner'] as String? ?? 'Owner',
    pinSalt: json['pinSalt'] as String? ?? '',
    pinHash: json['pinHash'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    address: json['address'] as String? ?? '',
    email: json['email'] as String? ?? '',
    gstin: json['gstin'] as String? ?? '',
    logoBase64: json['logoBase64'] as String? ?? '',
  );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.sku,
    required this.unit,
    required this.quantity,
    required this.reorderLevel,
    required this.costPrice,
    required this.sellingPrice,
  });
  final String id;
  final String name;
  final String category;
  final String sku;
  final String unit;
  final double quantity;
  final double reorderLevel;
  final double costPrice;
  final double sellingPrice;

  bool get isLow => quantity <= reorderLevel;
  Product copyWith({
    String? name,
    String? category,
    String? sku,
    String? unit,
    double? quantity,
    double? reorderLevel,
    double? costPrice,
    double? sellingPrice,
  }) => Product(
    id: id,
    name: name ?? this.name,
    category: category ?? this.category,
    sku: sku ?? this.sku,
    unit: unit ?? this.unit,
    quantity: quantity ?? this.quantity,
    reorderLevel: reorderLevel ?? this.reorderLevel,
    costPrice: costPrice ?? this.costPrice,
    sellingPrice: sellingPrice ?? this.sellingPrice,
  );
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'sku': sku,
    'unit': unit,
    'quantity': quantity,
    'reorderLevel': reorderLevel,
    'costPrice': costPrice,
    'sellingPrice': sellingPrice,
  };
  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    category: json['category'] as String? ?? 'General',
    sku: json['sku'] as String? ?? '',
    unit: json['unit'] as String? ?? 'pcs',
    quantity: _number(json['quantity']),
    reorderLevel: _number(json['reorderLevel']),
    costPrice: _number(json['costPrice']),
    sellingPrice: _number(json['sellingPrice']),
  );
}

class Contact {
  const Contact({
    required this.id,
    required this.name,
    this.company = '',
    this.phone = '',
    this.email = '',
    this.note = '',
  });
  final String id;
  final String name;
  final String company;
  final String phone;
  final String email;
  final String note;
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'company': company,
    'phone': phone,
    'email': email,
    'note': note,
  };
  factory Contact.fromJson(Map<String, dynamic> json) => Contact(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    company: json['company'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    email: json['email'] as String? ?? '',
    note: json['note'] as String? ?? '',
  );
}

class SaleLine {
  const SaleLine({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.price,
  });
  final String productId;
  final String name;
  final double quantity;
  final String unit;
  final double price;
  double get total => quantity * price;
  Map<String, Object?> toJson() => {
    'productId': productId,
    'name': name,
    'quantity': quantity,
    'unit': unit,
    'price': price,
  };
  factory SaleLine.fromJson(Map<String, dynamic> json) => SaleLine(
    productId: json['productId'] as String? ?? '',
    name: json['name'] as String? ?? '',
    quantity: _number(json['quantity']),
    unit: json['unit'] as String? ?? 'pcs',
    price: _number(json['price']),
  );
}

class Sale {
  const Sale({
    required this.id,
    required this.number,
    required this.createdAt,
    required this.customer,
    required this.paymentMethod,
    required this.lines,
    required this.received,
  });
  final String id;
  final String number;
  final DateTime createdAt;
  final String customer;
  final String paymentMethod;
  final List<SaleLine> lines;
  final double received;
  double get total => lines.fold(0, (sum, line) => sum + line.total);
  double get paid => received.clamp(0, total).toDouble();
  double get change => paymentMethod == 'Cash'
      ? (received - total).clamp(0, double.infinity).toDouble()
      : 0;
  double get due => (total - paid).clamp(0, double.infinity).toDouble();
  Map<String, Object?> toJson() => {
    'id': id,
    'number': number,
    'createdAt': createdAt.toIso8601String(),
    'customer': customer,
    'paymentMethod': paymentMethod,
    'lines': lines.map((line) => line.toJson()).toList(),
    'paid': paid,
    'received': received,
  };
  factory Sale.fromJson(Map<String, dynamic> json) => Sale(
    id: json['id'] as String? ?? '',
    number: json['number'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    customer: json['customer'] as String? ?? 'Walk-in',
    paymentMethod: json['paymentMethod'] as String? ?? 'Cash',
    lines: (json['lines'] as List? ?? [])
        .map(
          (line) => SaleLine.fromJson(Map<String, dynamic>.from(line as Map)),
        )
        .toList(),
    received: _number(json['received'] ?? json['paid']),
  );
}

class Purchase {
  const Purchase({
    required this.id,
    required this.number,
    required this.createdAt,
    required this.supplier,
    required this.lines,
    this.note = '',
  });
  final String id;
  final String number;
  final DateTime createdAt;
  final String supplier;
  final List<SaleLine> lines;
  final String note;
  double get total => lines.fold(0, (sum, line) => sum + line.total);
  Map<String, Object?> toJson() => {
    'id': id,
    'number': number,
    'createdAt': createdAt.toIso8601String(),
    'supplier': supplier,
    'lines': lines.map((line) => line.toJson()).toList(),
    'note': note,
  };
  factory Purchase.fromJson(Map<String, dynamic> json) => Purchase(
    id: json['id'] as String? ?? '',
    number: json['number'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    supplier: json['supplier'] as String? ?? '',
    lines: (json['lines'] as List? ?? [])
        .map(
          (line) => SaleLine.fromJson(Map<String, dynamic>.from(line as Map)),
        )
        .toList(),
    note: json['note'] as String? ?? '',
  );
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.value,
    required this.createdAt,
    this.note = '',
  });
  final String id;
  final String productName;
  final String type;
  final double quantity;
  final double value;
  final DateTime createdAt;
  final String note;
  Map<String, Object?> toJson() => {
    'id': id,
    'productName': productName,
    'type': type,
    'quantity': quantity,
    'value': value,
    'createdAt': createdAt.toIso8601String(),
    'note': note,
  };
  factory StockMovement.fromJson(Map<String, dynamic> json) => StockMovement(
    id: json['id'] as String? ?? '',
    productName: json['productName'] as String? ?? '',
    type: json['type'] as String? ?? 'restock',
    quantity: _number(json['quantity']),
    value: _number(json['value']),
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    note: json['note'] as String? ?? '',
  );
}

double _number(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
