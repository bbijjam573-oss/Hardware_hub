import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'json_platform_stub.dart'
    if (dart.library.io) 'json_platform_io.dart'
    if (dart.library.js_interop) 'json_platform_web.dart'
    as storage;

class AppDatabase extends ChangeNotifier {
  static const legacyKey = 'hardware_hub_data_v1';
  final SharedPreferencesAsync _legacyPreferences = SharedPreferencesAsync();
  Map<String, dynamic> _data = {
    'schemaVersion': 2,
    'shop': null,
    'products': <dynamic>[],
    'customers': <dynamic>[],
    'suppliers': <dynamic>[],
    'sales': <dynamic>[],
    'purchases': <dynamic>[],
    'movements': <dynamic>[],
  };

  bool get isSetUp => _data['shop'] is Map;
  ShopProfile? get shop {
    final value = _data['shop'];
    return value is Map
        ? ShopProfile.fromJson(Map<String, dynamic>.from(value))
        : null;
  }

  List<Product> get products => _decodeList('products', Product.fromJson);
  List<Contact> get customers => _decodeList('customers', Contact.fromJson);
  List<Contact> get suppliers => _decodeList('suppliers', Contact.fromJson);
  List<Sale> get sales =>
      _decodeList('sales', Sale.fromJson)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<Purchase> get purchases =>
      _decodeList('purchases', Purchase.fromJson)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<StockMovement> get movements =>
      _decodeList('movements', StockMovement.fromJson)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  double get stockValue =>
      products.fold(0, (sum, item) => sum + item.quantity * item.costPrice);
  List<Product> get lowStock =>
      products.where((item) => item.isLow).toList()
        ..sort((a, b) => a.quantity.compareTo(b.quantity));
  double get todaySales {
    final now = DateTime.now();
    return sales
        .where(
          (sale) =>
              sale.createdAt.year == now.year &&
              sale.createdAt.month == now.month &&
              sale.createdAt.day == now.day,
        )
        .fold(0, (sum, sale) => sum + sale.total);
  }

  String get backupJson => const JsonEncoder.withIndent('  ').convert(_data);

  List<T> _decodeList<T>(String key, T Function(Map<String, dynamic>) decode) =>
      ((_data[key] as List?) ?? [])
          .map((value) => decode(Map<String, dynamic>.from(value as Map)))
          .toList();

  Future<void> load() async {
    var raw = await storage.readDatabase();
    raw ??= await _legacyPreferences.getString(legacyKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('The shop database is not a JSON object.');
      }
      final old = Map<String, dynamic>.from(decoded);
      _data = {
        'schemaVersion': 2,
        'shop': old['shop'],
        'products': old['products'] is List ? old['products'] : <dynamic>[],
        'customers': old['customers'] is List ? old['customers'] : <dynamic>[],
        'suppliers': old['suppliers'] is List ? old['suppliers'] : <dynamic>[],
        'sales': old['sales'] is List ? old['sales'] : <dynamic>[],
        'purchases': old['purchases'] is List ? old['purchases'] : <dynamic>[],
        'movements': old['movements'] is List ? old['movements'] : <dynamic>[],
      };
      await _write(notify: false);
    } else {
      await _write(notify: false);
    }
    notifyListeners();
  }

  Future<void> _write({bool notify = true}) async {
    await storage.writeDatabase(jsonEncode(_data));
    if (notify) notifyListeners();
  }

  void notifyChanged() => notifyListeners();
  Future<String> get location => storage.databaseLocation();
  Future<void> exportBackup() => storage.exportJson(backupJson);

  Future<void> setupShop({
    required String name,
    required String owner,
    required String pin,
    String phone = '',
    String address = '',
    String email = '',
    String gstin = '',
    String logoBase64 = '',
    bool notify = true,
  }) async {
    final salt = List.generate(
      16,
      (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final hash = sha256.convert(utf8.encode('$salt:$pin')).toString();
    _data['shop'] = ShopProfile(
      name: name.trim(),
      owner: owner.trim(),
      pinSalt: salt,
      pinHash: hash,
      phone: phone.trim(),
      address: address.trim(),
      email: email.trim(),
      gstin: gstin.trim(),
      logoBase64: logoBase64,
    ).toJson();
    await _write(notify: notify);
  }

  Future<void> updateShopDetails({
    required String name,
    required String owner,
    required String phone,
    required String address,
    required String email,
    required String gstin,
    required String logoBase64,
    bool notify = true,
  }) async {
    final current = shop;
    if (current == null) return;
    _data['shop'] = ShopProfile(
      name: name.trim(),
      owner: owner.trim(),
      phone: phone.trim(),
      address: address.trim(),
      email: email.trim(),
      gstin: gstin.trim(),
      logoBase64: logoBase64,
      pinSalt: current.pinSalt,
      pinHash: current.pinHash,
    ).toJson();
    await _write(notify: notify);
  }

  bool verifyPin(String pin) {
    final profile = shop;
    if (profile == null) return false;
    return sha256.convert(utf8.encode('${profile.pinSalt}:$pin')).toString() ==
        profile.pinHash;
  }

  Future<void> changePin(String pin, {bool notify = true}) async {
    final profile = shop;
    if (profile == null) return;
    await setupShop(
      name: profile.name,
      owner: profile.owner,
      pin: pin,
      phone: profile.phone,
      address: profile.address,
      email: profile.email,
      gstin: profile.gstin,
      logoBase64: profile.logoBase64,
      notify: notify,
    );
  }

  Future<String?> saveProduct(
    Product product, {
    bool isNew = false,
    bool notify = true,
  }) async {
    final list = List<Map<String, dynamic>>.from(
      (_data['products'] as List).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    if (product.sku.trim().isNotEmpty &&
        list.any(
          (item) =>
              item['id'] != product.id &&
              '${item['sku']}'.toLowerCase() ==
                  product.sku.trim().toLowerCase(),
        )) {
      return 'That SKU is already used by another product.';
    }
    final index = list.indexWhere((item) => item['id'] == product.id);
    if (index < 0) {
      list.insert(0, Map<String, dynamic>.from(product.toJson()));
      if (isNew && product.quantity > 0) {
        _addMovement(
          StockMovement(
            id: _id(),
            productName: product.name,
            type: 'opening',
            quantity: product.quantity,
            value: product.quantity * product.costPrice,
            createdAt: DateTime.now(),
            note: 'Opening stock',
          ),
        );
      }
    } else {
      list[index] = product.toJson();
    }
    _data['products'] = list;
    await _write(notify: notify);
    return null;
  }

  Future<void> deleteProduct(String id) async {
    _data['products'] = (_data['products'] as List)
        .where((item) => (item as Map)['id'] != id)
        .toList();
    await _write();
  }

  Future<String?> createSale(Sale sale, {bool notify = true}) async {
    final productsList = List<Map<String, dynamic>>.from(
      (_data['products'] as List).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    final required = <String, double>{};
    for (final line in sale.lines) {
      required.update(
        line.productId,
        (value) => value + line.quantity,
        ifAbsent: () => line.quantity,
      );
    }
    for (final entry in required.entries) {
      final index = productsList.indexWhere((item) => item['id'] == entry.key);
      if (index < 0) return 'A product in this sale no longer exists.';
      final stock = _toDouble(productsList[index]['quantity']);
      if (entry.value > stock) {
        return 'Not enough stock for ${productsList[index]['name']}. Available: ${_qty(stock)}.';
      }
    }
    for (final entry in required.entries) {
      final index = productsList.indexWhere((item) => item['id'] == entry.key);
      productsList[index]['quantity'] =
          _toDouble(productsList[index]['quantity']) - entry.value;
    }
    _data['products'] = productsList;
    final sales = List<dynamic>.from(_data['sales'] as List)
      ..insert(0, sale.toJson());
    _data['sales'] = sales;
    for (final line in sale.lines) {
      _addMovement(
        StockMovement(
          id: _id(),
          productName: line.name,
          type: 'sale',
          quantity: line.quantity,
          value: line.total,
          createdAt: sale.createdAt,
          note: sale.number,
        ),
      );
    }
    await _write(notify: notify);
    return null;
  }

  Future<String?> createPurchase(
    Purchase purchase, {
    bool notify = true,
  }) async {
    final productsList = List<Map<String, dynamic>>.from(
      (_data['products'] as List).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    for (final line in purchase.lines) {
      if (!productsList.any((item) => item['id'] == line.productId)) {
        return 'A product in this purchase no longer exists.';
      }
    }
    for (final line in purchase.lines) {
      final index = productsList.indexWhere(
        (item) => item['id'] == line.productId,
      );
      productsList[index]['quantity'] =
          _toDouble(productsList[index]['quantity']) + line.quantity;
      _addMovement(
        StockMovement(
          id: _id(),
          productName: line.name,
          type: 'purchase',
          quantity: line.quantity,
          value: line.total,
          createdAt: purchase.createdAt,
          note: purchase.number,
        ),
      );
    }
    _data['products'] = productsList;
    final purchases = List<dynamic>.from(_data['purchases'] as List)
      ..insert(0, purchase.toJson());
    _data['purchases'] = purchases;
    await _write(notify: notify);
    return null;
  }

  void _addMovement(StockMovement movement) {
    final list = List<dynamic>.from(_data['movements'] as List)
      ..insert(0, movement.toJson());
    _data['movements'] = list;
  }

  Future<void> saveContact(
    String collection,
    Contact contact, {
    bool notify = true,
  }) async {
    if (collection != 'customers' && collection != 'suppliers') {
      throw ArgumentError.value(collection, 'collection');
    }
    final list = List<Map<String, dynamic>>.from(
      (_data[collection] as List).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    final index = list.indexWhere((item) => item['id'] == contact.id);
    if (index < 0) {
      list.insert(0, contact.toJson());
    } else {
      list[index] = contact.toJson();
    }
    _data[collection] = list;
    await _write(notify: notify);
  }

  Future<void> deleteContact(String collection, String id) async {
    if (collection != 'customers' && collection != 'suppliers') {
      throw ArgumentError.value(collection, 'collection');
    }
    _data[collection] = (_data[collection] as List)
        .where((item) => (item as Map)['id'] != id)
        .toList();
    await _write();
  }
}

String _id() => DateTime.now().microsecondsSinceEpoch.toString();
double _toDouble(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
String _qty(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);
