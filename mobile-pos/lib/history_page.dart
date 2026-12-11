import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'app_toast.dart';
import 'brand_colors.dart';
import 'currency_input_formatter.dart';
import 'floating_nav_bar.dart';
import 'offline_store.dart';
import 'pos_models.dart';
import 'receipt_settings.dart';

const String _historyBackendUrl = 'https://kasir.madignet.site/api';

class HistoryPage extends StatefulWidget {
  final Map<String, String> apiHeaders;
  final BlueThermalPrinter printer;
  final String kasirName;
  final ReceiptSettings receiptSettings;
  final void Function(BuildContext context, AppNavTab tab)? onNavigateTab;

  const HistoryPage({
    super.key,
    required this.apiHeaders,
    required this.printer,
    required this.kasirName,
    this.receiptSettings = ReceiptSettings.defaults,
    this.onNavigateTab,
  });

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  bool _isOfflineFallback = false;
  String? _errorMessage;
  List<Map<String, dynamic>> _orders = [];
  String _searchQuery = '';
  String _methodFilter = 'Semua';
  String? _busyShareInvoice;
  String? _busyPrintInvoice;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

    final pendingRaw = await OfflineStore.getPendingOrders();
    final pendingOrders = pendingRaw.reversed
        .map<Map<String, dynamic>>((o) => {...o, 'is_pending': true})
        .toList();

    String? friendlyMsg;

    try {
      final response = await http
          .get(
            Uri.parse('$_historyBackendUrl/orders'),
            headers: widget.apiHeaders,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final serverOrders = List<Map<String, dynamic>>.from(
          data['data'] ?? [],
        );
        await OfflineStore.cacheTodayOrders(serverOrders);

        final serverInvoices = serverOrders
            .map((o) => (o['invoice_number'] ?? '').toString())
            .where((inv) => inv.isNotEmpty)
            .toSet();
        final uniquePending = pendingOrders
            .where(
              (o) => !serverInvoices
                  .contains((o['invoice_number'] ?? '').toString()),
            )
            .toList();

        if (!mounted) return;
        setState(() {
          _orders = [...uniquePending, ...serverOrders];
          _isOfflineFallback = false;
          _errorMessage = null;
          _loading = false;
        });
        return;
      }

      friendlyMsg =
          'Gagal memuat riwayat dari server (HTTP ${response.statusCode}).';
    } on SocketException {
      friendlyMsg = 'Mode offline: tidak dapat terhubung ke server.';
    } on http.ClientException {
      friendlyMsg = 'Mode offline: tidak dapat terhubung ke server.';
    } on TimeoutException {
      friendlyMsg = 'Koneksi ke server terlalu lama.';
    } catch (_) {
      friendlyMsg = 'Gagal memuat riwayat terbaru dari server.';
    }

    final cachedRaw = await OfflineStore.getCachedTodayOrders();
    final cachedOrders = cachedRaw
        .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final cachedInvoices = cachedOrders
        .map((o) => (o['invoice_number'] ?? '').toString())
        .where((inv) => inv.isNotEmpty)
        .toSet();
    final uniquePending = pendingOrders
        .where(
          (o) =>
              !cachedInvoices.contains((o['invoice_number'] ?? '').toString()),
        )
        .toList();

    if (!mounted) return;
    setState(() {
      _orders = [...uniquePending, ...cachedOrders];
      _isOfflineFallback = true;
      _errorMessage = friendlyMsg;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _filteredOrders {
    return _orders.where((order) {
      final method = (order['payment_method'] ?? 'cash')
          .toString()
          .toLowerCase();
      final matchesMethod = switch (_methodFilter) {
        'Tunai' => method == 'cash',
        'QRIS' => method != 'cash',
        _ => true,
      };
      if (!matchesMethod) return false;

      if (_searchQuery.isEmpty) return true;
      final invoice = (order['invoice_number'] ?? '').toString().toLowerCase();
      final rawCustomer = (order['customer_name'] ?? '').toString().trim();
      final customer =
          (rawCustomer.isEmpty ? 'umum' : rawCustomer).toLowerCase();
      return invoice.contains(_searchQuery) || customer.contains(_searchQuery);
    }).toList();
  }

  double _parseDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? 0.0;
    return 0.0;
  }

  String _formatDate(String raw) {
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw;
    }
  }

  List<Map<String, dynamic>> _buildItems(List rawItems) {
    return rawItems.map<Map<String, dynamic>>((i) {
      final item = i is Map ? i : <String, dynamic>{};
      final pName = (item['product_name'] ?? 'Produk').toString();
      final vName = item['variant_name'];
      final fullName = (vName != null && vName.toString().isNotEmpty)
          ? '$pName - $vName'
          : pName;
      return {
        'name': fullName,
        'quantity': (item['quantity'] is num)
            ? (item['quantity'] as num).toInt()
            : (int.tryParse(item['quantity']?.toString() ?? '1') ?? 1),
        'price': _parseDouble(item['price']),
        'subtotal': _parseDouble(item['subtotal']),
        'toppings': item['toppings'] is List ? item['toppings'] : [],
      };
    }).toList();
  }

  List<String> _extractToppings(dynamic rawToppings) {
    if (rawToppings is! List) return [];
    final result = <String>[];
    for (final top in rawToppings) {
      final tn = top is String
          ? top
          : (top is Map ? (top['topping_name'] as String? ?? '') : '');
      if (tn.trim().isNotEmpty) result.add(tn.trim());
    }
    return result;
  }

  Future<void> _printReceipt({
    required String invoice,
    required String customer,
    required String method,
    required double total,
    required String createdAt,
    required List<Map<String, dynamic>> items,
    String orderType = 'dine_in',
    double deliveryFee = 0,
    double? itemsSubtotal,
  }) async {
    if (_busyPrintInvoice != null) return;

    final isConnected = await widget.printer.isConnected;
    if (isConnected != true) {
      if (!mounted) return;
      showAppToast(
        context,
        'Printer belum terhubung. Sambungkan printer di menu Setting terlebih dahulu.',
        type: AppToastType.warning,
      );
      return;
    }

    setState(() => _busyPrintInvoice = invoice);

    try {
      await widget.receiptSettings.printHeader(widget.printer);
      await ReceiptSettings.printField(widget.printer, 'No', invoice);
      await ReceiptSettings.printField(widget.printer, 'Tgl', createdAt);
      await ReceiptSettings.printField(
        widget.printer,
        'Kasir',
        widget.kasirName,
      );
      await ReceiptSettings.printField(
        widget.printer,
        'Pelanggan',
        customer.isEmpty ? 'Umum' : customer,
      );
      await ReceiptSettings.printField(
        widget.printer,
        'Tipe',
        orderTypeLabel(orderType),
      );
      await ReceiptSettings.printDivider(widget.printer);

      for (final item in items) {
        final String itemName = (item['name'] ?? '').toString();
        for (final wrapped in ReceiptSettings.wrapText(itemName)) {
          await widget.printer.printCustom(wrapped, 1, 0);
        }
        final int qty = item['quantity'] as int;
        final double price = item['price'] as double;
        final double sub = item['subtotal'] as double;
        await ReceiptSettings.printField(
          widget.printer,
          '$qty x ${formatThousands(price.round())}',
          formatThousands(sub.round()),
        );
        for (final tn in _extractToppings(item['toppings'])) {
          for (final wrapped in ReceiptSettings.wrapText('+ $tn')) {
            await widget.printer.printCustom(wrapped, 1, 0);
          }
        }
      }

      await ReceiptSettings.printDivider(widget.printer);
      if (deliveryFee > 0) {
        final menuSub = itemsSubtotal ?? (total - deliveryFee);
        await ReceiptSettings.printField(widget.printer, 'Subtotal', formatRupiah(menuSub));
        await ReceiptSettings.printField(widget.printer, 'Ongkir', formatRupiah(deliveryFee));
      }
      await ReceiptSettings.printField(widget.printer, 'TOTAL', formatRupiah(total));
      await ReceiptSettings.printField(widget.printer, 'Metode', method.toUpperCase());
      await widget.printer.printNewLine();
      await widget.receiptSettings.printFooter(widget.printer, reprint: true);

      if (mounted) {
        showAppToast(
          context,
          'Struk berhasil dicetak.',
          type: AppToastType.success,
        );
      }
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Gagal mencetak struk. Periksa koneksi printer.',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyPrintInvoice = null);
      }
    }
  }

  Future<void> _shareAsImage({
    required String invoice,
    required String customer,
    required String method,
    required double total,
    required String createdAt,
    required List<Map<String, dynamic>> items,
    String orderType = 'dine_in',
    double deliveryFee = 0,
    double? itemsSubtotal,
  }) async {
    if (_busyShareInvoice != null || !mounted) return;

    setState(() => _busyShareInvoice = invoice);

    final repaintKey = GlobalKey();
    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    var removed = false;

    entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -10000,
        top: 0,
        child: IgnorePointer(
          child: Material(
            color: Colors.transparent,
            child: RepaintBoundary(
              key: repaintKey,
              child: _ReceiptImageWidget(
                invoice: invoice,
                customer: customer,
                method: method,
                total: total,
                createdAt: createdAt,
                items: items,
                kasirName: widget.kasirName,
                settings: widget.receiptSettings,
                orderType: orderType,
                deliveryFee: deliveryFee,
                itemsSubtotal: itemsSubtotal,
              ),
            ),
          ),
        ),
      ),
    );

    overlay.insert(entry);

    try {
      RenderRepaintBoundary? boundary;
      for (var i = 0; i < 5; i++) {
        await WidgetsBinding.instance.endOfFrame;
        boundary = repaintKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
        if (boundary != null && !boundary.debugNeedsPaint) break;
      }

      if (boundary == null) throw Exception('Gagal merender struk.');

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final Uint8List pngBytes = byteData!.buffer.asUint8List();

      entry.remove();
      removed = true;

      final tempDir = await getTemporaryDirectory();
      final safe = invoice.replaceAll(RegExp(r'[^\w]'), '_');
      final file = File('${tempDir.path}/struk_$safe.png');
      await file.writeAsBytes(pngBytes);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        subject: 'Struk Belanja',
        text: 'Struk Belanja - $invoice\n$createdAt',
      );
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          'Gagal membagikan gambar struk.',
          type: AppToastType.error,
        );
      }
    } finally {
      if (!removed) {
        entry.remove();
      }
      if (mounted) {
        setState(() => _busyShareInvoice = null);
      }
    }
  }

  void _showOrderDetailSheet(Map<String, dynamic> order) {
    final invoice = (order['invoice_number'] ?? '').toString();
    final customer = (order['customer_name'] ?? '').toString().trim();
    final orderType = (order['order_type'] ?? 'dine_in').toString();
    final deliveryFee = _parseDouble(order['delivery_fee']);
    final itemsSubtotal = _parseDouble(order['subtotal']);
    final total = _parseDouble(order['total']);
    final method = (order['payment_method'] ?? 'cash').toString();
    final createdAt = _formatDate((order['created_at'] ?? '').toString());
    final items = _buildItems(
      order['items'] is List ? order['items'] as List : [],
    );
    final isPending = order['is_pending'] == true;
    final isCash = method.toLowerCase() == 'cash';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final isSharing = _busyShareInvoice == invoice;
            final isPrinting = _busyPrintInvoice == invoice;

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (_, scrollController) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Detail Transaksi',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    invoice,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                if (isPending) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Menunggu Sync',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isCash
                                        ? Colors.blue.shade50
                                        : Colors.purple.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    method.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isCash
                                          ? Colors.blue.shade700
                                          : Colors.purple.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _detailMetaRow('Waktu', createdAt),
                            _detailMetaRow('Kasir', widget.kasirName),
                            _detailMetaRow(
                              'Pelanggan',
                              customer.isEmpty ? 'Umum' : customer,
                            ),
                            _detailMetaRow('Tipe', orderTypeLabel(orderType)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Daftar Item (${items.length})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollController,
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const Divider(height: 14),
                          itemBuilder: (_, idx) {
                            final item = items[idx];
                            final int qty = item['quantity'] as int;
                            final double price = item['price'] as double;
                            final double sub = item['subtotal'] as double;
                            final toppings = _extractToppings(item['toppings']);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${qty}x ${item['name']}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      formatRupiah(sub),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '@ ${formatRupiah(price)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                ...toppings.map(
                                  (tn) => Padding(
                                    padding: const EdgeInsets.only(
                                      left: 10,
                                      top: 2,
                                    ),
                                    child: Text(
                                      '+ $tn',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const Divider(height: 20),
                      if (deliveryFee > 0) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Subtotal',
                              style: TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                            Text(
                              formatRupiah(itemsSubtotal > 0 ? itemsSubtotal : (total - deliveryFee)),
                              style: const TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Ongkos Kirim',
                              style: TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                            Text(
                              formatRupiah(deliveryFee),
                              style: const TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Pembayaran',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            formatRupiah(total),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: kBrandBlue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isSharing
                                  ? null
                                  : () async {
                                      setSheetState(() {});
                                      await _shareAsImage(
                                        invoice: invoice,
                                        customer: customer,
                                        method: method,
                                        total: total,
                                        createdAt: createdAt,
                                        items: items,
                                        orderType: orderType,
                                        deliveryFee: deliveryFee,
                                        itemsSubtotal: itemsSubtotal,
                                      );
                                      if (sheetCtx.mounted) {
                                        setSheetState(() {});
                                      }
                                    },
                              icon: isSharing
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.share, size: 17),
                              label: Text(
                                isSharing ? 'Menyiapkan...' : 'Share Struk',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: kBrandBlue,
                                side: const BorderSide(color: kBrandBlue),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: isPrinting
                                  ? null
                                  : () async {
                                      setSheetState(() {});
                                      await _printReceipt(
                                        invoice: invoice,
                                        customer: customer,
                                        method: method,
                                        total: total,
                                        createdAt: createdAt,
                                        items: items,
                                        orderType: orderType,
                                        deliveryFee: deliveryFee,
                                        itemsSubtotal: itemsSubtotal,
                                      );
                                      if (sheetCtx.mounted) {
                                        setSheetState(() {});
                                      }
                                    },
                              icon: isPrinting
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.print, size: 17),
                              label: Text(
                                isPrinting ? 'Mencetak...' : 'Print Ulang',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kBrandBlue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _detailMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          const Text(': ', style: TextStyle(fontSize: 12, color: Colors.grey)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    double totalOmzet = 0;
    double cashTotal = 0;
    double qrisTotal = 0;
    int pendingCount = 0;

    for (final order in _orders) {
      final total = _parseDouble(order['total']);
      final method = (order['payment_method'] ?? 'cash')
          .toString()
          .toLowerCase();
      totalOmzet += total;
      if (method == 'cash') {
        cashTotal += total;
      } else {
        qrisTotal += total;
      }
      if (order['is_pending'] == true) {
        pendingCount++;
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kBrandBlue.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kBrandBlue.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ringkasan Hari Ini',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: kBrandBlueDeep,
                  ),
                ),
              ),
              if (pendingCount > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$pendingCount Pending',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange.shade900,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: kBrandBlue.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_orders.length} Transaksi',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: kBrandBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatRupiah(totalOmzet),
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: kBrandBlue,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tunai: ${formatRupiah(cashTotal)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'QRIS: ${formatRupiah(qrisTotal)}',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final invoice = (order['invoice_number'] ?? '').toString();
    final customer = (order['customer_name'] ?? '').toString().trim();
    final orderType = (order['order_type'] ?? 'dine_in').toString();
    final deliveryFee = _parseDouble(order['delivery_fee']);
    final itemsSubtotal = _parseDouble(order['subtotal']);
    final total = _parseDouble(order['total']);
    final method = (order['payment_method'] ?? 'cash').toString();
    final createdAt = _formatDate((order['created_at'] ?? '').toString());
    final items = _buildItems(
      order['items'] is List ? order['items'] as List : [],
    );
    final isPending = order['is_pending'] == true;
    final isCash = method.toLowerCase() == 'cash';
    final isSharing = _busyShareInvoice == invoice;
    final isPrinting = _busyPrintInvoice == invoice;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showOrderDetailSheet(order),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long, size: 18, color: kBrandBlue),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      invoice,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (isPending) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Offline',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isCash
                          ? Colors.blue.shade50
                          : Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      method.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isCash
                            ? Colors.blue.shade700
                            : Colors.purple.shade700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                customer.isEmpty ? 'Pelanggan: Umum' : 'Pelanggan: $customer',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              Text(
                createdAt,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              ...items.take(3).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Row(
                        children: [
                          const SizedBox(width: 4),
                          Text(
                            '• ${item['quantity']}x ',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Expanded(
                            child: Text(
                              item['name'],
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            formatRupiah(item['subtotal']),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
              if (items.length > 3)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '+ ${items.length - 3} item lainnya • Ketuk untuk detail',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: kBrandBlue,
                    ),
                  ),
                ),
              const Divider(height: 18),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(
                    formatRupiah(total),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: kBrandBlue,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton.icon(
                        icon: isSharing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.share, size: 15),
                        label: Text(
                          isSharing ? 'Menyiapkan...' : 'Share',
                          style: const TextStyle(fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kBrandBlue,
                          side: const BorderSide(color: kBrandBlue),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: isSharing
                            ? null
                            : () => _shareAsImage(
                                  invoice: invoice,
                                  customer: customer,
                                  method: method,
                                  total: total,
                                  createdAt: createdAt,
                                  items: items,
                                  orderType: orderType,
                                  deliveryFee: deliveryFee,
                                  itemsSubtotal: itemsSubtotal,
                                ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        icon: isPrinting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.print, size: 15),
                        label: Text(
                          isPrinting ? 'Mencetak...' : 'Print Ulang',
                          style: const TextStyle(fontSize: 12),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kBrandBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: isPrinting
                            ? null
                            : () => _printReceipt(
                                  invoice: invoice,
                                  customer: customer,
                                  method: method,
                                  total: total,
                                  createdAt: createdAt,
                                  items: items,
                                  orderType: orderType,
                                  deliveryFee: deliveryFee,
                                  itemsSubtotal: itemsSubtotal,
                                ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredOrders;
    final hasFilter = _searchQuery.isNotEmpty || _methodFilter != 'Semua';

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Riwayat Hari Ini'),
        backgroundColor: kBrandBlue,
        foregroundColor: Colors.white,
        leading: const BackButton(),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _loadOrders,
          ),
        ],
      ),
      bottomNavigationBar: widget.onNavigateTab == null
          ? null
          : FloatingNavBar(
              currentTab: AppNavTab.history,
              onTabSelected: (tab) => widget.onNavigateTab!(context, tab),
            ),
      body: RefreshIndicator(
        color: kBrandBlue,
        onRefresh: _loadOrders,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 110),
          children: [
            if (_isOfflineFallback &&
                _errorMessage != null &&
                _orders.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off,
                      size: 18,
                      color: Colors.orange.shade800,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _loading ? null : _loadOrders,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.orange.shade900,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                      ),
                      child: const Text('Muat Ulang'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_orders.isNotEmpty) ...[
              _buildSummaryCard(),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'Cari invoice atau pelanggan...',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade400,
                  ),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: kBrandBlue, width: 1.5),
                  ),
                ),
                style: const TextStyle(fontSize: 13),
                onChanged: (val) {
                  setState(() => _searchQuery = val.trim().toLowerCase());
                },
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    const labels = ['Semua', 'Tunai', 'QRIS'];
                    final label = labels[idx];
                    final selected = _methodFilter == label;
                    return ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      selectedColor: kBrandBlue,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : Colors.black87,
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (_) {
                        setState(() => _methodFilter = label);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_loading && _orders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: kBrandBlue),
                    SizedBox(height: 12),
                    Text('Memuat riwayat...'),
                  ],
                ),
              )
            else if (_orders.isEmpty && _errorMessage != null)
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 36,
                    horizontal: 20,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off,
                        size: 56,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kBrandBlue,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _loadOrders,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else if (_orders.isEmpty)
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 44, horizontal: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.receipt_long, size: 56, color: Colors.grey),
                      SizedBox(height: 12),
                      Text(
                        'Belum ada transaksi hari ini.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              )
            else if (filtered.isEmpty)
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 36,
                    horizontal: 20,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 48,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Transaksi tidak ditemukan.',
                        style: TextStyle(color: Colors.black54),
                      ),
                      if (hasFilter) ...[
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _methodFilter = 'Semua';
                            });
                          },
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Reset Filter'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              ...filtered.map(_buildOrderCard),
          ],
        ),
      ),
    );
  }
}

class _ReceiptImageWidget extends StatelessWidget {
  final String invoice;
  final String customer;
  final String method;
  final double total;
  final String createdAt;
  final List<Map<String, dynamic>> items;
  final String kasirName;
  final ReceiptSettings settings;
  final String orderType;
  final double deliveryFee;
  final double? itemsSubtotal;

  const _ReceiptImageWidget({
    required this.invoice,
    required this.customer,
    required this.method,
    required this.total,
    required this.createdAt,
    required this.items,
    required this.kasirName,
    required this.settings,
    this.orderType = 'dine_in',
    this.deliveryFee = 0,
    this.itemsSubtotal,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            settings.store,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Courier',
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          ...settings.header.map(
            (line) => Text(
              line,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Courier', fontSize: 11),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(thickness: 1),
          _row('No', invoice),
          _row('Tgl', createdAt),
          _row('Kasir', kasirName),
          _row('Pelanggan', customer.isEmpty ? 'Umum' : customer),
          _row('Tipe', orderTypeLabel(orderType)),
          const Divider(thickness: 1),
          ...items.map((item) {
            final int qty = item['quantity'] as int;
            final double price = item['price'] as double;
            final double sub = item['subtotal'] as double;
            final List tops = item['toppings'] ?? [];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['name'] ?? '',
                  style: const TextStyle(
                    fontFamily: 'Courier',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$qty x ${price.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontFamily: 'Courier',
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      sub.toStringAsFixed(0),
                      style: const TextStyle(
                        fontFamily: 'Courier',
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                ...tops.map((top) {
                  final tn = top is String
                      ? top
                      : (top['topping_name'] as String? ?? '');
                  return Text(
                    '+ $tn',
                    style: const TextStyle(
                      fontFamily: 'Courier',
                      fontSize: 10,
                      color: Colors.grey,
                    ),
                  );
                }),
                const SizedBox(height: 4),
              ],
            );
          }),
          const Divider(thickness: 1),
          if (deliveryFee > 0) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Subtotal',
                  style: TextStyle(fontFamily: 'Courier', fontSize: 11),
                ),
                Text(
                  formatRupiah((itemsSubtotal != null && itemsSubtotal! > 0) ? itemsSubtotal! : (total - deliveryFee)),
                  style: const TextStyle(fontFamily: 'Courier', fontSize: 11),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Ongkir',
                  style: TextStyle(fontFamily: 'Courier', fontSize: 11),
                ),
                Text(
                  formatRupiah(deliveryFee),
                  style: const TextStyle(fontFamily: 'Courier', fontSize: 11),
                ),
              ],
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'TOTAL',
                style: TextStyle(
                  fontFamily: 'Courier',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                formatRupiah(total),
                style: const TextStyle(
                  fontFamily: 'Courier',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          _row('Metode', method.toUpperCase()),
          const SizedBox(height: 12),
          ...settings.footer.map(
            (line) => Text(
              line,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Courier', fontSize: 11),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(fontFamily: 'Courier', fontSize: 11),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontFamily: 'Courier', fontSize: 11),
          ),
        ),
      ],
    );
  }
}
