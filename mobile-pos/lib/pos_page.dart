import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'app_toast.dart';
import 'brand_colors.dart';
import 'currency_input_formatter.dart';
import 'expense_page.dart';
import 'floating_nav_bar.dart';
import 'history_page.dart';
import 'login_page.dart';
import 'offline_store.dart';
import 'pos_checkout_sheet.dart';
import 'pos_dialogs.dart';
import 'pos_models.dart';
import 'receipt_settings.dart';
import 'reconciliation_page.dart';
import 'settings_page.dart';

const String backendUrl = 'https://kasir.madignet.site/api';

class PosHomePage extends StatefulWidget {
  final String apiToken;
  final String kasirName;

  const PosHomePage({
    super.key,
    required this.apiToken,
    required this.kasirName,
  });

  @override
  State<PosHomePage> createState() => _PosHomePageState();
}

class _PosHomePageState extends State<PosHomePage> {
  final BlueThermalPrinter _printer = BlueThermalPrinter.instance;
  final List<BluetoothDevice> _devices = [];
  final List<CartItem> _cart = [];
  final List<Product> _products = [];
  final List<Topping> _toppings = [];

  BluetoothDevice? _selectedDevice;
  bool _connected = false;
  bool _syncing = false;
  bool _loadingProducts = false;
  String _status = 'Menyiapkan printer...';
  String _customerName = '';
  String _paymentMethod = 'cash';
  String _amountPaid = '';
  String _orderType = 'dine_in';
  double _deliveryFee = 0.0;

  bool _isOnline = true;
  int _pendingOrderCount = 0;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<int?>? _printerStateSubscription;

  double get _subtotal => _cart.fold(0, (value, item) => value + item.subtotal);

  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  String? _selectedCategory;

  List<String> get _categories {
    final set = <String>{};
    for (final p in _products) {
      if (p.categoryName != null && p.categoryName!.trim().isNotEmpty) {
        set.add(p.categoryName!.trim());
      }
    }
    return set.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  List<Product> get _filteredProducts {
    return _products.where((p) {
      final matchesCategory = _selectedCategory == null ||
          _selectedCategory!.isEmpty ||
          (p.categoryName != null &&
              p.categoryName!.trim().toLowerCase() ==
                  _selectedCategory!.trim().toLowerCase());
      final matchesSearch =
          _searchQuery.isEmpty || p.name.toLowerCase().contains(_searchQuery);
      return matchesCategory && matchesSearch;
    }).toList();
  }

  String _currentAppVersion = '0.0.0';
  ReceiptSettings _receiptSettings = ReceiptSettings.defaults;

  @override
  void initState() {
    super.initState();
    _printerStateSubscription = _printer.onStateChanged().listen((state) {
      if (!mounted) return;
      final isConnected = state == BlueThermalPrinter.CONNECTED;
      setState(() {
        _connected = isConnected;
        _status = isConnected ? 'Printer terhubung.' : 'Printer terputus.';
      });
    });
    _refreshDevices();
    _fetchProducts();
    _fetchToppings();
    _loadReceiptSettings();
    _loadAppVersion();
    _initConnectivity();
    _refreshPendingOrderCount();
  }

  Future<void> _loadAppVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _currentAppVersion = info.version;
    });
    _checkAppUpdate();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _connectivitySubscription?.cancel();
    _printerStateSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    _updateOnlineStatus(result);

    _connectivitySubscription =
        Connectivity().onConnectivityChanged.listen(_updateOnlineStatus);
  }

  void _updateOnlineStatus(List<ConnectivityResult> results) {
    final wasOnline = _isOnline;
    final isOnline = results.any((r) => r != ConnectivityResult.none);

    if (!mounted) return;
    setState(() {
      _isOnline = isOnline;
    });

    if (!wasOnline && isOnline) {
      _showMessage('Koneksi kembali online.', type: AppToastType.success);
      _fetchProducts();
      _fetchToppings();
      _loadReceiptSettings();
      _syncPendingOrders();
    } else if (wasOnline && !isOnline) {
      _showMessage(
        'Koneksi terputus. Mode offline aktif.',
        type: AppToastType.warning,
      );
    }
  }

  Future<void> _refreshPendingOrderCount() async {
    final pending = await OfflineStore.getPendingOrders();
    if (!mounted) return;
    setState(() {
      _pendingOrderCount = pending.length;
    });
  }

  Future<void> _checkAppUpdate() async {
    try {
      final response = await http.get(Uri.parse('$backendUrl/app-version'));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final latestVersion = data['latest_version'] ?? '1.0.0';
        final downloadUrl =
            data['download_url'] ?? 'https://kasir.madignet.site/download-apk';
        final changelog =
            data['changelog'] ?? 'Peningkatan performa dan perbaikan bug.';

        if (_isVersionNewer(_currentAppVersion, latestVersion)) {
          if (!mounted) return;
          showAppUpdateDialog(
            context,
            currentAppVersion: _currentAppVersion,
            latestVersion: latestVersion,
            downloadUrl: downloadUrl,
            changelog: changelog,
          );
        }
      }
    } catch (_) {}
  }

  bool _isVersionNewer(String current, String latest) {
    try {
      final currentParts =
          current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
      final latestParts =
          latest.split('.').map((e) => int.tryParse(e) ?? 0).toList();

      for (int i = 0; i < latestParts.length; i++) {
        final c = i < currentParts.length ? currentParts[i] : 0;
        final l = latestParts[i];
        if (l > c) return true;
        if (l < c) return false;
      }
    } catch (_) {}
    return false;
  }

  Map<String, String> get _apiHeaders => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-Api-Token': widget.apiToken,
      };

  Future<ReceiptSettings> _loadReceiptSettings() async {
    final cached = await ReceiptSettings.loadCached();
    if (mounted) setState(() => _receiptSettings = cached);
    final latest = await ReceiptSettings.fetch(backendUrl, _apiHeaders);
    if (mounted) setState(() => _receiptSettings = latest);
    return latest;
  }

  Future<void> _fetchProducts() async {
    setState(() {
      _loadingProducts = true;
    });

    try {
      final response = await http
          .get(Uri.parse('$backendUrl/products'), headers: _apiHeaders)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final jsonBody = jsonDecode(response.body) as Map<String, dynamic>;
        final data = jsonBody['data'] as List<dynamic>;
        final products = data
            .map((item) => Product.fromJson(item as Map<String, dynamic>))
            .toList();

        await OfflineStore.cacheProducts(data);

        if (!mounted) return;
        setState(() {
          _products
            ..clear()
            ..addAll(products);
        });
      } else {
        _showMessage(
          'Gagal memuat produk: ${response.statusCode}',
          type: AppToastType.warning,
        );
        await _loadCachedProducts();
      }
    } catch (_) {
      await _loadCachedProducts();
    }

    if (!mounted) return;
    setState(() {
      _loadingProducts = false;
    });
  }

  Future<void> _loadCachedProducts() async {
    final cached = await OfflineStore.getCachedProducts();
    if (cached.isEmpty) {
      _showMessage(
        'Tidak ada koneksi & belum ada menu tersimpan. Sambungkan internet minimal sekali.',
        type: AppToastType.error,
      );
      return;
    }

    final products = cached
        .map((item) => Product.fromJson(item as Map<String, dynamic>))
        .toList();

    if (!mounted) return;
    setState(() {
      _products
        ..clear()
        ..addAll(products);
    });
    _showMessage(
      'Mode offline: menampilkan menu tersimpan terakhir.',
      type: AppToastType.warning,
    );
  }

  Future<void> _fetchToppings() async {
    try {
      final response = await http
          .get(Uri.parse('$backendUrl/toppings'), headers: _apiHeaders)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final jsonBody = jsonDecode(response.body) as Map<String, dynamic>;
        final data = jsonBody['data'] as List<dynamic>;
        final toppings = data
            .map((item) => Topping.fromJson(item as Map<String, dynamic>))
            .toList();

        await OfflineStore.cacheToppings(data);

        if (!mounted) return;
        setState(() {
          _toppings
            ..clear()
            ..addAll(toppings);
        });
      } else {
        await _loadCachedToppings();
      }
    } catch (_) {
      await _loadCachedToppings();
    }
  }

  Future<void> _loadCachedToppings() async {
    final cached = await OfflineStore.getCachedToppings();
    if (cached.isEmpty) return;

    final toppings = cached
        .map((item) => Topping.fromJson(item as Map<String, dynamic>))
        .toList();

    if (!mounted) return;
    setState(() {
      _toppings
        ..clear()
        ..addAll(toppings);
    });
  }

  Future<void> _refreshDevices() async {
    setState(() {
      _status = 'Meminta izin dan memuat daftar printer...';
    });

    await _requestPermissions();

    try {
      final bool? connected = await _printer.isConnected;
      final List<BluetoothDevice> devices = await _printer.getBondedDevices();

      if (!mounted) return;

      setState(() {
        _devices
          ..clear()
          ..addAll(devices);
        _selectedDevice = _devices.isNotEmpty ? _devices.first : null;
        _connected = connected == true;
        _status = _devices.isEmpty
            ? 'Tidak ada printer terpasang. Silakan pair printer di pengaturan Bluetooth.'
            : 'Pilih printer lalu tekan Connect.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = 'Gagal memuat printer: $error';
      });
    }
  }

  Future<void> _requestPermissions() async {
    final statuses = await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    if (statuses.values.any(
      (status) => status.isDenied || status.isPermanentlyDenied,
    )) {
      _showMessage(
        'Berikan izin Bluetooth agar printer dapat digunakan.',
        type: AppToastType.warning,
      );
    }
  }

  Future<void> _addProductToCart(Product product) async {
    Variant? selectedVariant =
        product.variants.isNotEmpty ? product.variants.first : null;
    var chosenToppings = <Topping>[];

    final showToppings = product.allowTopping && _toppings.isNotEmpty;

    if (product.variants.isNotEmpty || showToppings) {
      final result = await showProductOptionsDialog(
        context,
        product: product,
        allToppings: _toppings,
      );
      if (result == null) return;
      selectedVariant = result.variant;
      chosenToppings = result.toppings;
    }

    final existing = _cart.firstWhere(
      (item) =>
          item.product.id == product.id &&
          item.variant?.id == selectedVariant?.id &&
          _areToppingsEqual(item.toppings, chosenToppings),
      orElse: () => CartItem(id: product.id, product: product),
    );

    if (_cart.contains(existing)) {
      setState(() {
        existing.quantity++;
      });
    } else {
      setState(() {
        _cart.add(
          CartItem(
            id: product.id,
            product: product,
            variant: selectedVariant,
            toppings: chosenToppings,
          ),
        );
      });
    }
  }

  void _removeCartItem(CartItem item) {
    setState(() {
      _cart.remove(item);
    });
  }

  void _changeQuantity(CartItem item, int delta) {
    setState(() {
      final newQty = item.quantity + delta;
      if (newQty >= 1) {
        item.quantity = newQty.clamp(1, 999);
      }
    });
  }

  Future<void> _connectPrinter() async {
    if (_selectedDevice == null) {
      _showMessage('Pilih printer terlebih dahulu.', type: AppToastType.warning);
      return;
    }

    try {
      await _printer.connect(_selectedDevice!);
      if (!mounted) return;
      setState(() {
        _connected = true;
        _status = 'Printer terhubung.';
      });
      _showMessage('Printer terhubung.', type: AppToastType.success);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connected = false;
        _status = 'Gagal terhubung: $error';
      });
      _showMessage('Gagal terhubung ke printer.', type: AppToastType.error);
    }
  }

  Future<void> _disconnectPrinter() async {
    await _printer.disconnect();
    if (!mounted) return;
    setState(() {
      _connected = false;
      _status = 'Printer terputus.';
    });
  }

  Future<void> _printReceiptCustom({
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
  }) async {
    if (!_connected) {
      _showMessage(
        'Printer belum terhubung. Silakan sambungkan di menu Setting.',
        type: AppToastType.warning,
      );
      return;
    }

    try {
      await _receiptSettings.printHeader(_printer);

      await ReceiptSettings.printField(_printer, 'No', invoiceNumber);
      await ReceiptSettings.printField(_printer, 'Tgl', createdAt);
      await ReceiptSettings.printField(_printer, 'Kasir', widget.kasirName);
      await ReceiptSettings.printField(
        _printer,
        'Pelanggan',
        customerName.isEmpty ? 'Umum' : customerName,
      );
      await ReceiptSettings.printField(
        _printer,
        'Tipe',
        orderTypeLabel(orderType),
      );
      await ReceiptSettings.printDivider(_printer);

      for (final item in items) {
        final String label = (item['name'] ?? 'Produk').toString();
        for (final wrapped in ReceiptSettings.wrapText(label)) {
          await _printer.printCustom(wrapped, 1, 0);
        }

        final int qty = (item['quantity'] as num?)?.toInt() ?? 1;
        final double price = (item['price'] as num?)?.toDouble() ?? 0;
        final double itemSubtotal =
            (item['subtotal'] as num?)?.toDouble() ?? (qty * price);

        await ReceiptSettings.printField(
          _printer,
          '$qty x ${formatThousands(price.round())}',
          formatThousands(itemSubtotal.round()),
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
            for (final wrapped in ReceiptSettings.wrapText(topText)) {
              await _printer.printCustom(wrapped, 1, 0);
            }
          }
        }
      }

      await ReceiptSettings.printDivider(_printer);

      if (deliveryFee > 0) {
        final menuSub = itemsSubtotal ?? (subtotal - deliveryFee);
        await ReceiptSettings.printField(_printer, 'Subtotal', formatRupiah(menuSub));
        await ReceiptSettings.printField(_printer, 'Ongkir', formatRupiah(deliveryFee));
      }

      await ReceiptSettings.printField(_printer, 'TOTAL', formatRupiah(subtotal));
      await ReceiptSettings.printField(
        _printer,
        'Metode',
        paymentMethod.toLowerCase() == 'cash' ? 'CASH' : 'QRIS',
      );

      if (paymentMethod.toLowerCase() == 'cash' && amountPaid > 0) {
        await ReceiptSettings.printField(_printer, 'Tunai', formatRupiah(amountPaid));
        await ReceiptSettings.printField(_printer, 'Kembali', formatRupiah(change));
      }

      await _printer.printNewLine();
      await _receiptSettings.printFooter(_printer);
      _showMessage('Struk berhasil dicetak.', type: AppToastType.success);
    } catch (error) {
      _showMessage('Gagal mencetak struk: $error', type: AppToastType.error);
    }
  }

  int get _totalCartItems =>
      _cart.fold(0, (sum, item) => sum + item.quantity);

  int _productQtyInCart(String productId) => _cart
      .where((item) => item.product.id == productId)
      .fold(0, (sum, item) => sum + item.quantity);

  Future<void> _refreshCatalog() async {
    await Future.wait([_fetchProducts(), _fetchToppings()]);
  }

  Future<void> _confirmClearCart({VoidCallback? onCleared}) async {
    if (_cart.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kosongkan Keranjang?'),
        content: Text(
          'Hapus semua $_totalCartItems item dari keranjang saat ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
            ),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() {
        _cart.clear();
      });
      onCleared?.call();
    }
  }

  PrinterStateSnapshot _printerSnapshot() => (
        devices: List<BluetoothDevice>.unmodifiable(_devices),
        selectedDevice: _selectedDevice,
        connected: _connected,
        status: _status,
      );

  void _navigateToTab(
    BuildContext navContext,
    AppNavTab targetTab, {
    required AppNavTab? currentTab,
  }) {
    if (targetTab == currentTab) return;
    if (targetTab == AppNavTab.pos) {
      Navigator.of(navContext).popUntil((route) => route.isFirst);
      return;
    }

    Widget page;
    switch (targetTab) {
      case AppNavTab.expense:
        page = ExpensePage(
          apiHeaders: _apiHeaders,
          kasirName: widget.kasirName,
          onNavigateTab: (ctx, tab) =>
              _navigateToTab(ctx, tab, currentTab: AppNavTab.expense),
        );
        break;
      case AppNavTab.reconciliation:
        page = ReconciliationPage(
          apiHeaders: _apiHeaders,
          printer: _printer,
          kasirName: widget.kasirName,
          receiptSettings: _receiptSettings,
          onNavigateTab: (ctx, tab) =>
              _navigateToTab(ctx, tab, currentTab: AppNavTab.reconciliation),
        );
        break;
      case AppNavTab.history:
        page = HistoryPage(
          apiHeaders: _apiHeaders,
          printer: _printer,
          kasirName: widget.kasirName,
          receiptSettings: _receiptSettings,
          onNavigateTab: (ctx, tab) =>
              _navigateToTab(ctx, tab, currentTab: AppNavTab.history),
        );
        break;
      case AppNavTab.settings:
        page = SettingsPage(
          kasirName: widget.kasirName,
          isOnline: _isOnline,
          pendingOrderCount: _pendingOrderCount,
          receiptSettings: _receiptSettings,
          getPrinterState: _printerSnapshot,
          onRefreshDevices: _refreshDevices,
          onSelectDevice: (device) {
            if (mounted) {
              setState(() => _selectedDevice = device);
            }
          },
          onConnectPrinter: _connectPrinter,
          onDisconnectPrinter: _disconnectPrinter,
          onRefreshReceiptSettings: _loadReceiptSettings,
          onSyncPendingOrders: _syncPendingOrders,
          onNavigateTab: (ctx, tab) =>
              _navigateToTab(ctx, tab, currentTab: AppNavTab.settings),
        );
        break;
      default:
        return;
    }

    final route = PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => page,
      transitionDuration: const Duration(milliseconds: 160),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );

    if (currentTab == AppNavTab.pos) {
      Navigator.of(navContext).push(route);
    } else {
      Navigator.of(navContext).pushReplacement(route);
    }
  }

  bool _areToppingsEqual(List<Topping> a, List<Topping> b) {
    if (a.length != b.length) return false;
    final aIds = a.map((t) => t.id).toSet();
    final bIds = b.map((t) => t.id).toSet();
    return aIds.length == bIds.length && aIds.containsAll(bIds);
  }

  String _generateClientUuid() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20, 32)}';
  }

  Future<void> _syncOrder(String invoiceNumber) async {
    final totalWithDelivery = _subtotal + _deliveryFee;
    final payload = {
      'invoice_number': invoiceNumber,
      'client_uuid': _generateClientUuid(),
      'customer_name': _customerName,
      'order_type': _orderType,
      'subtotal': _subtotal,
      'delivery_fee': _deliveryFee,
      'total': totalWithDelivery,
      'payment_method': _paymentMethod,
      'status': 'completed',
      'created_at': DateTime.now().toIso8601String(),
      'items': _cart.map((item) => item.toJson()).toList(),
    };

    if (!_isOnline) {
      await _queueOrder(payload);
      return;
    }

    setState(() {
      _syncing = true;
    });

    try {
      final response = await http
          .post(
            Uri.parse('$backendUrl/orders/sync'),
            headers: _apiHeaders,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 201) {
        _showMessage(
          'Order berhasil disimpan ke dashboard.',
          type: AppToastType.success,
        );
      } else {
        await _queueOrder(payload);
      }
    } catch (_) {
      await _queueOrder(payload);
    }

    if (!mounted) return;
    setState(() {
      _syncing = false;
    });
  }

  Future<void> _queueOrder(Map<String, dynamic> payload) async {
    await OfflineStore.addPendingOrder(payload);
    await _refreshPendingOrderCount();
    _showMessage(
      'Tidak ada koneksi. Order disimpan & akan otomatis disinkronkan.',
      type: AppToastType.warning,
    );
  }

  Future<void> _syncPendingOrders() async {
    if (_syncing) return;

    final pending = await OfflineStore.getPendingOrders();
    if (pending.isEmpty) return;

    setState(() {
      _syncing = true;
    });

    var successCount = 0;
    var failCount = 0;

    for (final order in pending) {
      try {
        final response = await http
            .post(
              Uri.parse('$backendUrl/orders/sync'),
              headers: _apiHeaders,
              body: jsonEncode(order),
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 201) {
          await OfflineStore.removePendingOrder(
            order['invoice_number'] as String,
          );
          successCount++;
        } else {
          failCount++;
        }
      } catch (_) {
        failCount++;
        break;
      }
    }

    await _refreshPendingOrderCount();

    if (!mounted) return;
    setState(() {
      _syncing = false;
    });

    if (successCount > 0) {
      _showMessage(
        '$successCount order berhasil disinkronkan.'
        '${failCount > 0 ? ' $failCount masih tertunda.' : ''}',
        type: AppToastType.success,
      );
    } else if (failCount > 0) {
      _showMessage(
        'Sinkronisasi belum berhasil, akan dicoba lagi nanti.',
        type: AppToastType.warning,
      );
    }
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty) {
      _showMessage('Keranjang kosong. Tambahkan produk terlebih dahulu.');
      return;
    }

    final result = await showModalBottomSheet<CheckoutResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CheckoutSheet(
        backendUrl: backendUrl,
        total: _subtotal,
        itemCount: _totalCartItems,
        isOnline: _isOnline,
        apiHeaders: _apiHeaders,
      ),
    );

    if (result == null) {
      return;
    }

    _customerName = result.customerName;
    _paymentMethod = result.paymentMethod;
    _amountPaid = result.amountPaid;
    _orderType = result.orderType;
    _deliveryFee = result.deliveryFee;

    final invoiceNumber = _generateInvoiceNumber();
    await _syncOrder(invoiceNumber);

    final now = DateTime.now();
    final tanggalStr =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final currentCart = List<CartItem>.from(_cart);
    final currentCustomer = _customerName;
    final currentPayment = _paymentMethod;
    final currentAmountPaidStr = _amountPaid;
    final currentOrderType = _orderType;
    final currentDeliveryFee = _deliveryFee;
    final currentItemsSubtotal = _subtotal;
    final currentSubtotal = _subtotal + currentDeliveryFee;
    final amountPaidVal = (int.tryParse(
              currentAmountPaidStr.replaceAll(RegExp(r'[^0-9]'), ''),
            ) ??
            0)
        .toDouble();
    final changeVal =
        amountPaidVal > currentSubtotal ? amountPaidVal - currentSubtotal : 0.0;

    final formattedItems = currentCart.map<Map<String, dynamic>>((item) {
      final label = item.variant != null
          ? '${item.product.name} - ${item.variant!.name}'
          : item.product.name;

      final baseUnitPrice = item.variant?.price ?? item.product.price;
      return {
        'name': label,
        'quantity': item.quantity,
        'price': baseUnitPrice,
        'subtotal': item.subtotal,
        'toppings': item.toppings
            .map((t) => {'topping_name': t.name, 'price': t.price})
            .toList(),
      };
    }).toList();

    setState(() {
      _cart.clear();
      _customerName = '';
      _paymentMethod = 'cash';
      _amountPaid = '';
      _orderType = 'dine_in';
      _deliveryFee = 0.0;
    });

    if (!mounted) return;

    if (_connected) {
      await _printReceiptCustom(
        invoiceNumber: invoiceNumber,
        customerName: currentCustomer,
        paymentMethod: currentPayment,
        subtotal: currentSubtotal,
        amountPaid: amountPaidVal,
        change: changeVal,
        createdAt: tanggalStr,
        items: formattedItems,
        orderType: currentOrderType,
        deliveryFee: currentDeliveryFee,
        itemsSubtotal: currentItemsSubtotal,
      );
      if (!mounted) return;
      await showCheckoutSuccessDialog(
        context,
        invoiceNumber: invoiceNumber,
        subtotal: currentSubtotal,
        paymentMethod: currentPayment,
        amountPaid: amountPaidVal,
        change: changeVal,
        autoPrinted: true,
        orderType: currentOrderType,
        deliveryFee: currentDeliveryFee,
      );
    } else {
      await showCheckoutSuccessDialog(
        context,
        invoiceNumber: invoiceNumber,
        subtotal: currentSubtotal,
        paymentMethod: currentPayment,
        amountPaid: amountPaidVal,
        change: changeVal,
        autoPrinted: false,
        orderType: currentOrderType,
        deliveryFee: currentDeliveryFee,
        onPreviewAndPrint: () async {
          final thermalLines = buildThermalLines(
            receiptSettings: _receiptSettings,
            kasirName: widget.kasirName,
            invoiceNumber: invoiceNumber,
            customerName: currentCustomer,
            paymentMethod: currentPayment,
            subtotal: currentSubtotal,
            amountPaid: amountPaidVal,
            change: changeVal,
            createdAt: tanggalStr,
            items: formattedItems,
            orderType: currentOrderType,
            deliveryFee: currentDeliveryFee,
            itemsSubtotal: currentItemsSubtotal,
          );
          if (!mounted) return;
          await showReceiptPreviewDialog(
            context,
            thermalLines: thermalLines,
            onPrint: () => _printReceiptCustom(
              invoiceNumber: invoiceNumber,
              customerName: currentCustomer,
              paymentMethod: currentPayment,
              subtotal: currentSubtotal,
              amountPaid: amountPaidVal,
              change: changeVal,
              createdAt: tanggalStr,
              items: formattedItems,
              orderType: currentOrderType,
              deliveryFee: currentDeliveryFee,
              itemsSubtotal: currentItemsSubtotal,
            ),
          );
        },
      );
    }
  }

  String _generateInvoiceNumber() {
    final now = DateTime.now();
    final datePart =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final timePart =
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    final suffix =
        '${chars[rng.nextInt(chars.length)]}${chars[rng.nextInt(chars.length)]}';

    return 'INV-$datePart-$timePart-$suffix';
  }

  void _showMessage(
    String message, {
    AppToastType type = AppToastType.info,
  }) {
    if (!mounted) return;
    showAppToast(context, message, type: type);
  }

  void _logout() {
    showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Konfirmasi Keluar'),
          content: const Text(
            'Apakah Anda yakin ingin keluar dari akun kasir ini?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
              ),
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    ).then((confirmed) async {
      if (confirmed == true) {
        await OfflineStore.clearSession();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
        );
      }
    });
  }

  Widget _buildCategoryChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? kBrandBlue : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? kBrandBlue : Colors.grey.shade300,
              width: 1.2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: kBrandBlue.withValues(alpha: 0.28),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.grey.shade800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBanner() {
    if (!_isOnline) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.cloud_off, size: 18, color: Colors.orange.shade800),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Mode Offline — Transaksi disimpan lokal'
                '${_pendingOrderCount > 0 ? ' ($_pendingOrderCount antrean)' : ''}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.orange.shade900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_pendingOrderCount > 0) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: kBrandBlue.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kBrandBlue.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_upload_outlined,
              size: 18,
              color: kBrandBlue,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$_pendingOrderCount order menunggu sinkronisasi',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: kBrandBlueDeep,
                ),
              ),
            ),
            TextButton(
              onPressed: _syncing ? null : _syncPendingOrders,
              style: TextButton.styleFrom(
                foregroundColor: kBrandBlue,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 32),
              ),
              child: Text(_syncing ? 'Sync...' : 'Sync'),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildProductSection({
    required int productColumns,
    required double aspectRatio,
    required double gridBottomPadding,
  }) {
    final displayProducts = _filteredProducts;
    final categoryList = _categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: _selectedCategory != null &&
                              _selectedCategory!.isNotEmpty
                          ? 'Cari di $_selectedCategory...'
                          : 'Cari menu...',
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
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 0,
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
                        borderSide: const BorderSide(
                          color: kBrandBlue,
                          width: 1.5,
                        ),
                      ),
                    ),
                    style: const TextStyle(fontSize: 13),
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val.trim().toLowerCase();
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Text(
                  '${displayProducts.length} item',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (categoryList.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                _buildCategoryChip(
                  label: 'Semua (${_products.length})',
                  isSelected:
                      _selectedCategory == null || _selectedCategory!.isEmpty,
                  onTap: () {
                    setState(() {
                      _selectedCategory = null;
                    });
                  },
                ),
                const SizedBox(width: 6),
                ...categoryList.map((cat) {
                  final count = _products
                      .where(
                        (p) =>
                            p.categoryName != null &&
                            p.categoryName!.trim().toLowerCase() ==
                                cat.trim().toLowerCase(),
                      )
                      .length;
                  final isSelected = _selectedCategory != null &&
                      _selectedCategory!.trim().toLowerCase() ==
                          cat.trim().toLowerCase();
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _buildCategoryChip(
                      label: '$cat ($count)',
                      isSelected: isSelected,
                      onTap: () {
                        setState(() {
                          _selectedCategory = isSelected ? null : cat;
                        });
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: RefreshIndicator(
            color: kBrandBlue,
            onRefresh: _refreshCatalog,
            child: _loadingProducts
                ? const Center(child: CircularProgressIndicator())
                : displayProducts.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          24,
                          48,
                          24,
                          gridBottomPadding,
                        ),
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 48,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _searchQuery.isNotEmpty && _selectedCategory != null
                                ? 'Menu "$_searchQuery" tidak ditemukan di kategori $_selectedCategory'
                                : _searchQuery.isNotEmpty
                                    ? 'Menu "$_searchQuery" tidak ditemukan'
                                    : _selectedCategory != null
                                        ? 'Tidak ada produk di kategori $_selectedCategory'
                                        : 'Tidak ada produk tersedia',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                          if (_selectedCategory != null ||
                              _searchQuery.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Center(
                              child: TextButton.icon(
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text(
                                  'Reset Filter',
                                  style: TextStyle(fontSize: 12),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _selectedCategory = null;
                                    _searchQuery = '';
                                    _searchController.clear();
                                  });
                                },
                              ),
                            ),
                          ],
                        ],
                      )
                    : GridView.builder(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          2,
                          12,
                          gridBottomPadding,
                        ),
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: productColumns,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: aspectRatio,
                        ),
                        itemCount: displayProducts.length,
                        itemBuilder: (context, index) {
                          final product = displayProducts[index];
                          final qtyInCart = _productQtyInCart(product.id);
                          final hasOptions = product.variants.isNotEmpty ||
                              (product.allowTopping && _toppings.isNotEmpty);

                          return Card(
                            elevation: qtyInCart > 0 ? 3 : 1,
                            color: Colors.white,
                            clipBehavior: Clip.antiAlias,
                            margin: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: qtyInCart > 0
                                    ? kBrandBlue
                                    : Colors.grey.shade200,
                                width: qtyInCart > 0 ? 1.6 : 1,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _addProductToCart(product),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Stack(
                                      children: [
                                        Container(
                                          width: double.infinity,
                                          height: double.infinity,
                                          padding: const EdgeInsets.all(8),
                                          color:
                                              kBrandBlue.withValues(alpha: 0.06),
                                          child: product.imageUrl != null &&
                                                  product.imageUrl!.isNotEmpty
                                              ? Image.network(
                                                  product.imageUrl!,
                                                  fit: BoxFit.contain,
                                                  loadingBuilder: (
                                                    context,
                                                    child,
                                                    loadingProgress,
                                                  ) {
                                                    if (loadingProgress ==
                                                        null) {
                                                      return child;
                                                    }
                                                    return const Center(
                                                      child: SizedBox(
                                                        width: 20,
                                                        height: 20,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  errorBuilder: (
                                                    context,
                                                    error,
                                                    stackTrace,
                                                  ) =>
                                                      const Icon(
                                                    Icons.fastfood,
                                                    color: kBrandBlue,
                                                    size: 32,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.fastfood,
                                                  color: kBrandBlue,
                                                  size: 32,
                                                ),
                                        ),
                                        if (hasOptions)
                                          Positioned(
                                            top: 6,
                                            left: 6,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withValues(alpha: 0.92),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: kBrandBlue
                                                      .withValues(alpha: 0.25),
                                                ),
                                              ),
                                              child: const Text(
                                                'Opsi',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: kBrandBlue,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (qtyInCart > 0)
                                          Positioned(
                                            top: 6,
                                            right: 6,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: kBrandBlue,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '$qtyInCart',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      8,
                                      10,
                                      10,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          formatRupiah(product.price),
                                          style: const TextStyle(
                                            color: kBrandBlue,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildCartContent({
    VoidCallback? onMutate,
    bool showCheckoutButton = true,
    VoidCallback? onCheckoutPressed,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Keranjang',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: kBrandBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$_totalCartItems item',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: kBrandBlue,
                ),
              ),
            ),
            const Spacer(),
            if (_cart.isNotEmpty)
              TextButton.icon(
                onPressed: () => _confirmClearCart(onCleared: onMutate),
                icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                label: const Text('Kosongkan', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red.shade600,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _cart.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shopping_cart_outlined,
                        size: 40,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Keranjang masih kosong',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: _cart.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = _cart[index];
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.product.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                if (item.variant != null)
                                  Text(
                                    'Varian: ${item.variant!.name}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                if (item.toppings.isNotEmpty)
                                  Text(
                                    'Topping: ${item.toppings.map((t) => t.name).join(', ')}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Text(
                                  formatRupiah(item.subtotal),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: kBrandBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                    item.quantity <= 1
                                        ? Icons.delete_outline
                                        : Icons.remove,
                                    size: 18,
                                    color: item.quantity <= 1
                                        ? Colors.red.shade600
                                        : Colors.black87,
                                  ),
                                  onPressed: () {
                                    if (item.quantity <= 1) {
                                      _removeCartItem(item);
                                    } else {
                                      _changeQuantity(item, -1);
                                    }
                                    onMutate?.call();
                                  },
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Text(
                                    '${item.quantity}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(
                                    Icons.add,
                                    size: 18,
                                    color: kBrandBlue,
                                  ),
                                  onPressed: () {
                                    _changeQuantity(item, 1);
                                    onMutate?.call();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        const Divider(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Subtotal',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            Text(
              formatRupiah(_subtotal),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: kBrandBlue,
              ),
            ),
          ],
        ),
        if (showCheckoutButton) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (_cart.isEmpty || _syncing)
                  ? null
                  : (onCheckoutPressed ?? _checkout),
              icon: _syncing
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.payment),
              label: Text(
                _syncing
                    ? 'Memproses...'
                    : (_cart.isEmpty
                        ? 'Bayar'
                        : 'Bayar • ${formatRupiah(_subtotal)}'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: kBrandBlue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.grey.shade600,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _showCartBottomSheet() {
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
            return SizedBox(
              height: MediaQuery.sizeOf(sheetCtx).height * 0.72,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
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
                    const SizedBox(height: 10),
                    Expanded(
                      child: _buildCartContent(
                        onMutate: () => setSheetState(() {}),
                        onCheckoutPressed: () {
                          Navigator.of(sheetCtx).pop();
                          _checkout();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: const Text(
          "deo'ku",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          Tooltip(
            message: _isOnline
                ? (_pendingOrderCount > 0
                    ? '$_pendingOrderCount order menunggu sinkronisasi'
                    : 'Online')
                : 'Offline${_pendingOrderCount > 0 ? ' - $_pendingOrderCount order tertunda' : ''}',
            child: InkWell(
              onTap: _isOnline && _pendingOrderCount > 0
                  ? _syncPendingOrders
                  : null,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isOnline ? Icons.cloud_done : Icons.cloud_off,
                      size: 18,
                      color:
                          _isOnline ? Colors.greenAccent : Colors.orangeAccent,
                    ),
                    if (_pendingOrderCount > 0) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$_pendingOrderCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Tooltip(
            message: _connected
                ? 'Printer terhubung (Ketuk untuk Setting)'
                : 'Printer belum terhubung (Ketuk untuk Setting)',
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _navigateToTab(
                context,
                AppNavTab.settings,
                currentTab: AppNavTab.pos,
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.print_outlined, size: 19),
                    const SizedBox(width: 4),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _connected
                            ? Colors.greenAccent
                            : Colors.orangeAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
            onPressed: _logout,
          ),
        ],
      ),
      bottomNavigationBar: FloatingNavBar(
        currentTab: AppNavTab.pos,
        onTabSelected: (tab) =>
            _navigateToTab(context, tab, currentTab: AppNavTab.pos),
      ),
      body: LayoutBuilder(
        builder: (bodyContext, constraints) {
          final safeBodyBottom = MediaQuery.paddingOf(bodyContext).bottom;
          final cartBarBottom = max(safeBodyBottom, 76.0) + 8;
          final isWide = constraints.maxWidth >= 840;
          final productColumns = isWide ? 3 : 2;
          final aspectRatio = isWide ? 1.25 : 0.98;

          if (isWide) {
            return Column(
              children: [
                _buildStatusBanner(),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      8,
                      12,
                      safeBodyBottom + 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: _buildProductSection(
                            productColumns: productColumns,
                            aspectRatio: aspectRatio,
                            gridBottomPadding: 16,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: Card(
                            color: Colors.white,
                            elevation: 1,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(color: Colors.grey.shade200),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: _buildCartContent(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          return Stack(
            children: [
              Column(
                children: [
                  _buildStatusBanner(),
                  Expanded(
                    child: _buildProductSection(
                      productColumns: productColumns,
                      aspectRatio: aspectRatio,
                      gridBottomPadding:
                          keyboardOpen ? 16 : cartBarBottom + 76,
                    ),
                  ),
                ],
              ),
              if (!keyboardOpen)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: cartBarBottom,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: kBrandBlue.withValues(alpha: 0.16),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: _cart.isEmpty ? null : _showCartBottomSheet,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Row(
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: kBrandBlue
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Icon(
                                          Icons.shopping_bag_outlined,
                                          color: kBrandBlue,
                                          size: 20,
                                        ),
                                      ),
                                      if (_totalCartItems > 0)
                                        Positioned(
                                          top: -4,
                                          right: -4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: kBrandBlue,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '$_totalCartItems',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _cart.isEmpty
                                              ? 'Keranjang kosong'
                                              : '$_totalCartItems item • Lihat ▲',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          formatRupiah(_subtotal),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: kBrandBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed:
                              (_cart.isEmpty || _syncing) ? null : _checkout,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kBrandBlue,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: Colors.grey.shade300,
                            disabledForegroundColor: Colors.grey.shade600,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _syncing
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Bayar',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
