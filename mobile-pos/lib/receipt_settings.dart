import 'dart:convert';

import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Pengaturan struk dari server (menu Printer di web): nama toko, header,
/// footer, sisa kertas, dan potong otomatis. Disimpan di HP agar tetap
/// dipakai saat offline.
class ReceiptSettings {
  static const _cacheKey = 'receipt_settings_cache';
  static const int maxFeedLines = 8;

  final String store;
  final List<String> header;
  final List<String> footer;
  final int feedLines;
  final bool autoCut;

  const ReceiptSettings({
    required this.store,
    required this.header,
    required this.footer,
    required this.feedLines,
    required this.autoCut,
  });

  /// Nilai bawaan netral, dipakai bila pengaturan toko dari server belum terbaca.
  static const ReceiptSettings defaults = ReceiptSettings(
    store: 'TOKO',
    header: [],
    footer: ['Terima Kasih atas Kunjungan Anda!'],
    feedLines: 4,
    autoCut: false,
  );

  factory ReceiptSettings.fromJson(Map<String, dynamic> json) {
    List<String> lines(dynamic value) =>
        (value is List ? value : const []).map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList();

    final feed = (json['feed'] as num?)?.toInt() ?? defaults.feedLines;
    final store = (json['store'] as String?)?.trim();

    return ReceiptSettings(
      store: (store == null || store.isEmpty) ? defaults.store : store,
      header: lines(json['header']),
      footer: lines(json['footer']),
      feedLines: feed.clamp(0, maxFeedLines),
      autoCut: json['cut'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'store': store,
        'header': header,
        'footer': footer,
        'feed': feedLines,
        'cut': autoCut,
      };

  /// Pengaturan terakhir yang tersimpan di HP (atau bawaan).
  static Future<ReceiptSettings> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return defaults;
      return ReceiptSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return defaults;
    }
  }

  /// Ambil pengaturan terbaru dari server; gagal/offline = pakai cache.
  static Future<ReceiptSettings> fetch(String backendUrl, Map<String, String> headers) async {
    try {
      final response = await http
          .get(Uri.parse('$backendUrl/receipt-settings'), headers: headers)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final settings = ReceiptSettings.fromJson(body['data'] as Map<String, dynamic>);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey, jsonEncode(settings.toJson()));
        return settings;
      }
    } catch (_) {
      // Offline atau server lama tanpa endpoint ini: pakai cache.
    }
    return loadCached();
  }

  /// Lebar karakter kertas 58 mm.
  static const int paperWidth = 32;

  /// Word-wrap teks agar tidak terpotong di tengah kata/tanda baca pada kertas 32 kolom.
  static List<String> wrapText(String text, {int width = paperWidth}) {
    final words = text.trim().split(RegExp(r'\s+'));
    final lines = <String>[];
    var current = '';
    for (final word in words) {
      if (word.isEmpty) continue;
      if (current.isEmpty) {
        current = word;
      } else if (current.length + 1 + word.length <= width) {
        current = '$current $word';
      } else {
        lines.add(current);
        current = word;
      }
      while (current.length > width) {
        lines.add(current.substring(0, width));
        current = current.substring(width);
      }
    }
    if (current.isNotEmpty || lines.isEmpty) {
      lines.add(current);
    }
    return lines;
  }

  /// Baris "label ... nilai" dengan nilai rata kanan selebar kertas. Nilai yang
  /// terlalu panjang turun ke baris berikutnya, tetap rata kanan.
  /// (printLeftRight bawaan plugin memakai kolom tetap 15 karakter sehingga
  /// nilai panjang seperti nomor invoice tidak rata kanan.)
  static List<String> fieldLines(String label, String value, {int width = paperWidth}) {
    if (label.length + 1 + value.length <= width) {
      return [label + ' ' * (width - label.length - value.length) + value];
    }
    final lines = <String>[label];
    for (var i = 0; i < value.length; i += width) {
      final chunk = value.substring(i, i + width > value.length ? value.length : i + width);
      lines.add(chunk.padLeft(width));
    }
    return lines;
  }

  /// Cetak garis pemisah penuh 32 karakter.
  static Future<void> printDivider(BlueThermalPrinter printer) async {
    await printer.printCustom('-' * paperWidth, 1, 0);
  }

  /// Cetak baris info transaksi (No, Tgl, Kasir, Pelanggan).
  static Future<void> printField(BlueThermalPrinter printer, String label, String value) async {
    for (final line in fieldLines(label, value)) {
      await printer.printCustom(line, 1, 0);
    }
  }

  /// Cetak header toko (nama besar + baris header), diakhiri satu baris kosong.
  Future<void> printHeader(BlueThermalPrinter printer) async {
    await printer.printCustom(store, 3, 1);
    for (final line in header) {
      for (final wrapped in wrapText(line)) {
        await printer.printCustom(wrapped, 1, 1);
      }
    }
    await printer.printNewLine();
  }

  /// Cetak footer lalu dorong kertas sesuai pengaturan. Perintah potong hanya
  /// dikirim untuk printer ber-cutter; di printer tanpa cutter perintah itu
  /// mendorong kertas jauh ke posisi pisau (sisa kertas kosong panjang).
  Future<void> printFooter(BlueThermalPrinter printer, {bool reprint = false}) async {
    if (reprint) {
      await printer.printCustom('** CETAK ULANG **', 1, 1);
    }
    for (final line in footer) {
      for (final wrapped in wrapText(line)) {
        await printer.printCustom(wrapped, 1, 1);
      }
    }
    for (var i = 0; i < feedLines; i++) {
      await printer.printNewLine();
    }
    if (autoCut) {
      await printer.paperCut();
    }
  }
}
