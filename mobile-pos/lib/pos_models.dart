import 'package:flutter/material.dart';
import 'currency_input_formatter.dart';
import 'receipt_settings.dart';

class Product {
  final String id;
  final String name;
  final String description;
  final double price;
  final String? imageUrl;
  final List<Variant> variants;
  final bool allowTopping;
  final String? categoryId;
  final String? categoryName;

  const Product({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    this.imageUrl,
    required this.variants,
    this.allowTopping = true,
    this.categoryId,
    this.categoryName,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final price = json['base_price'] ?? 0;
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      price: (price is int) ? price.toDouble() : (price as num).toDouble(),
      imageUrl: json['image_url'] as String?,
      allowTopping: json['allow_topping'] as bool? ?? true,
      categoryId: json['category_id'] as String?,
      categoryName: json['category_name'] as String?,
      variants: (json['variants'] as List<dynamic>?)
              ?.map(
                (variant) => Variant.fromJson(variant as Map<String, dynamic>),
              )
              .toList() ??
          [],
    );
  }
}

class Variant {
  final String id;
  final String name;
  final double price;

  const Variant({required this.id, required this.name, required this.price});

  factory Variant.fromJson(Map<String, dynamic> json) {
    final price = json['price'] ?? 0;
    return Variant(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (price is int) ? price.toDouble() : (price as num).toDouble(),
    );
  }
}

class Topping {
  final String id;
  final String name;
  final double price;

  const Topping({required this.id, required this.name, required this.price});

  factory Topping.fromJson(Map<String, dynamic> json) {
    final price = json['price'] ?? 0;
    return Topping(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (price is int) ? price.toDouble() : (price as num).toDouble(),
    );
  }
}

class CartItem {
  final String id;
  final Product product;
  final Variant? variant;
  final List<Topping> toppings;
  int quantity;

  CartItem({
    required this.id,
    required this.product,
    this.variant,
    this.toppings = const [],
    this.quantity = 1,
  });

  double get unitPrice {
    final productPrice = variant?.price ?? product.price;
    return productPrice +
        toppings.fold(0, (sum, topping) => sum + topping.price);
  }

  double get subtotal => unitPrice * quantity;

  Map<String, dynamic> toJson() => {
        'product_id': id,
        'variant_id': variant?.id,
        'product_name': product.name,
        'variant_name': variant?.name,
        'quantity': quantity,
        'price': unitPrice,
        'subtotal': subtotal,
        'toppings': toppings
            .map(
              (topping) => {
                'topping_id': topping.id,
                'topping_name': topping.name,
                'price': topping.price,
              },
            )
            .toList(),
      };
}

/// Model baris teks untuk simulasi printer thermal 58mm.
class ThermalLine {
  final String text;
  final TextAlign align;
  final bool bold;
  final bool large;

  final String? left;
  final String? right;
  bool get isLeftRight => left != null && right != null;

  const ThermalLine(
    this.text, {
    this.align = TextAlign.left,
    this.bold = false,
    this.large = false,
  })  : left = null,
        right = null;

  ThermalLine.leftRight(
    String leftText,
    String rightText, {
    int width = 32,
    this.bold = false,
  })  : left = leftText,
        right = rightText,
        text = '',
        align = TextAlign.left,
        large = false;
}

double parsePosDouble(dynamic val) {
  if (val == null) return 0.0;
  if (val is num) return val.toDouble();
  if (val is String) return double.tryParse(val) ?? 0.0;
  return 0.0;
}

String orderTypeLabel(String? type) {
  switch (type) {
    case 'take_away':
      return 'Take Away';
    case 'delivery':
      return 'Delivery';
    default:
      return 'Minum di Tempat';
  }
}

/// Menghasilkan baris-baris teks persis seperti output printer thermal.
List<ThermalLine> buildThermalLines({
  required ReceiptSettings receiptSettings,
  required String kasirName,
  required String invoiceNumber,
  required String customerName,
  required String paymentMethod,
  required double subtotal,
  required double amountPaid,
  required double change,
  required String createdAt,
  required List<Map<String, dynamic>> items,
  String orderType = 'dine_in',
  double deliveryFee = 0,
  double? itemsSubtotal,
  int thermalWidth = 32,
}) {
  final lines = <ThermalLine>[];

  lines.add(
    ThermalLine(
      receiptSettings.store,
      align: TextAlign.center,
      bold: true,
      large: true,
    ),
  );
  for (final line in receiptSettings.header) {
    for (final wrapped in ReceiptSettings.wrapText(line, width: thermalWidth)) {
      lines.add(ThermalLine(wrapped, align: TextAlign.center));
    }
  }
  lines.add(const ThermalLine(''));

  for (final field in [
    ['No', invoiceNumber],
    ['Tgl', createdAt],
    ['Kasir', kasirName],
    ['Pelanggan', customerName.isEmpty ? 'Umum' : customerName],
    ['Tipe', orderTypeLabel(orderType)],
  ]) {
    for (final line
        in ReceiptSettings.fieldLines(field[0], field[1], width: thermalWidth)) {
      lines.add(ThermalLine(line));
    }
  }
  lines.add(ThermalLine('-' * thermalWidth, align: TextAlign.center));

  for (final item in items) {
    final String label = (item['name'] ?? 'Produk').toString();
    final int qty = (item['quantity'] as num?)?.toInt() ?? 1;
    final double price = parsePosDouble(item['price']);
    final double itemSubtotal = parsePosDouble(
      item['subtotal'] != null && parsePosDouble(item['subtotal']) > 0
          ? item['subtotal']
          : null,
    );
    final double realSubtotal = itemSubtotal > 0 ? itemSubtotal : qty * price;

    lines.add(ThermalLine(label, bold: true));
    lines.add(
      ThermalLine.leftRight(
        '$qty x ${formatThousands(price.round())}',
        formatThousands(realSubtotal.round()),
        width: thermalWidth,
      ),
    );

    final List<dynamic> toppings = item['toppings'] as List<dynamic>? ?? [];
    for (final top in toppings) {
      final String topName =
          top is String ? top : (top['topping_name'] as String? ?? '');
      final double topPrice =
          top is Map ? parsePosDouble(top['price']) : 0.0;
      if (topName.isNotEmpty) {
        final topText = topPrice > 0
            ? '+ $topName (${formatThousands(topPrice.round())})'
            : '+ $topName';
        lines.add(ThermalLine(topText));
      }
    }
  }

  lines.add(ThermalLine('-' * thermalWidth, align: TextAlign.center));

  if (deliveryFee > 0) {
    final menuSub = itemsSubtotal ?? (subtotal - deliveryFee);
    lines.add(
      ThermalLine.leftRight(
        'Subtotal',
        formatRupiah(menuSub),
        width: thermalWidth,
      ),
    );
    lines.add(
      ThermalLine.leftRight(
        'Ongkir',
        formatRupiah(deliveryFee),
        width: thermalWidth,
      ),
    );
  }

  lines.add(
    ThermalLine.leftRight(
      'TOTAL',
      formatRupiah(subtotal),
      width: thermalWidth,
      bold: true,
    ),
  );
  lines.add(
    ThermalLine.leftRight(
      'Metode',
      paymentMethod.toLowerCase() == 'cash' ? 'CASH' : 'QRIS',
      width: thermalWidth,
    ),
  );

  if (paymentMethod.toLowerCase() == 'cash' && amountPaid > 0) {
    lines.add(
      ThermalLine.leftRight(
        'Tunai',
        formatRupiah(amountPaid),
        width: thermalWidth,
      ),
    );
    lines.add(
      ThermalLine.leftRight(
        'Kembalian',
        formatRupiah(change),
        width: thermalWidth,
      ),
    );
  }

  lines.add(const ThermalLine(''));
  for (final line in receiptSettings.footer) {
    for (final wrapped in ReceiptSettings.wrapText(line, width: thermalWidth)) {
      lines.add(ThermalLine(wrapped, align: TextAlign.center));
    }
  }

  return lines;
}
