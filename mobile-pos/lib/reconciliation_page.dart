import 'dart:async';
import 'dart:convert';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'app_toast.dart';
import 'brand_colors.dart';
import 'currency_input_formatter.dart';
import 'floating_nav_bar.dart';
import 'receipt_settings.dart';

const String _reconBackendUrl = 'https://kasir.madignet.site/api';

class ReconciliationPage extends StatefulWidget {
  final Map<String, String> apiHeaders;
  final BlueThermalPrinter printer;
  final String kasirName;
  final ReceiptSettings receiptSettings;
  final void Function(BuildContext context, AppNavTab tab)? onNavigateTab;

  const ReconciliationPage({
    super.key,
    required this.apiHeaders,
    required this.printer,
    required this.kasirName,
    this.receiptSettings = ReceiptSettings.defaults,
    this.onNavigateTab,
  });

  @override
  State<ReconciliationPage> createState() => _ReconciliationPageState();
}

class _ReconciliationPageState extends State<ReconciliationPage> {
  bool _loading = false;
  bool _submitting = false;
  bool _printerConnected = false;
  String? _summaryError;
  double _cashSales = 0;
  double _qrisSales = 0;
  double _cashExpenses = 0;
  int _totalTransactions = 0;

  final TextEditingController _startingCashController = TextEditingController(text: '0');
  final TextEditingController _actualCashController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  String _shiftName = 'Harian';
  StreamSubscription<int?>? _printerStateSubscription;

  final List<String> _shifts = ['Harian', 'Shift 1 (Pagi)', 'Shift 2 (Sore/Malam)'];

  @override
  void initState() {
    super.initState();
    _checkPrinterStatus();
    _printerStateSubscription = widget.printer.onStateChanged().listen((state) {
      if (!mounted) return;
      setState(() {
        _printerConnected = state == BlueThermalPrinter.CONNECTED;
      });
    });
    _fetchSummary();
  }

  @override
  void dispose() {
    _printerStateSubscription?.cancel();
    _startingCashController.dispose();
    _actualCashController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _checkPrinterStatus() async {
    try {
      final connected = await widget.printer.isConnected;
      if (mounted) {
        setState(() => _printerConnected = connected == true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _printerConnected = false);
      }
    }
  }

  Future<void> _fetchSummary() async {
    setState(() {
      _loading = true;
      _summaryError = null;
    });
    _checkPrinterStatus();
    try {
      final res = await http
          .get(
            Uri.parse('$_reconBackendUrl/reconciliation/summary'),
            headers: widget.apiHeaders,
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (mounted) {
          setState(() {
            _cashSales = (data['cash_sales'] as num?)?.toDouble() ?? 0.0;
            _qrisSales = (data['qris_sales'] as num?)?.toDouble() ?? 0.0;
            _cashExpenses = (data['cash_expenses'] as num?)?.toDouble() ?? 0.0;
            _totalTransactions = (data['total_transactions'] as num?)?.toInt() ?? 0;
            _summaryError = null;
            _loading = false;
          });
        }
        return;
      }

      String detail = 'HTTP ${res.statusCode}';
      try {
        final body = jsonDecode(res.body);
        if (body is Map && body['message'] != null) {
          detail = body['message'].toString();
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _summaryError = 'Gagal memuat ringkasan kasir ($detail).';
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _summaryError = 'Offline atau server tidak terjangkau. Data penjualan sistem belum termuat.';
          _loading = false;
        });
      }
    }
  }

  double get _startingCash {
    final raw = _startingCashController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(raw) ?? 0.0;
  }

  double? get _actualCash {
    if (_actualCashController.text.trim().isEmpty) return null;
    final raw = _actualCashController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(raw);
  }

  double get _expectedCash {
    return _startingCash + _cashSales - _cashExpenses;
  }

  double? get _difference {
    if (_actualCash == null) return null;
    return _actualCash! - _expectedCash;
  }

  Future<void> _submitAndPrint() async {
    if (_summaryError != null) {
      showAppToast(
        context,
        'Muat ulang ringkasan kasir terlebih dahulu sebelum tutup kas.',
        type: AppToastType.warning,
      );
      return;
    }

    if (_actualCash == null) {
      showAppToast(
        context,
        'Uang fisik di laci wajib dihitung dan diisi',
        type: AppToastType.warning,
      );
      return;
    }

    final payload = {
      'shift_name': _shiftName,
      'starting_cash': _startingCash,
      'actual_cash': _actualCash,
      'notes': _notesController.text.trim(),
    };

    if (mounted) {
      setState(() => _submitting = true);
    }

    bool saved = false;
    String? submitError;
    Map<String, dynamic>? resultData;

    try {
      final res = await http
          .post(
            Uri.parse('$_reconBackendUrl/reconciliation'),
            headers: widget.apiHeaders,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200 || res.statusCode == 201) {
        final body = jsonDecode(res.body);
        saved = true;
        resultData = body['data'];
      } else {
        String? msg;
        try {
          final body = jsonDecode(res.body);
          if (body is Map && body['message'] != null) {
            msg = body['message'].toString();
          }
        } catch (_) {}
        submitError = 'Gagal menyimpan tutup kas (${res.statusCode})${msg != null ? ': $msg' : ''}.';
      }
    } catch (_) {
      submitError = 'Gagal terhubung ke server. Tutup kas belum tersimpan. Periksa koneksi internet lalu coba lagi.';
    }

    if (!mounted) return;
    setState(() => _submitting = false);

    if (!saved) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red),
              SizedBox(width: 8),
              Expanded(child: Text('Gagal Menyimpan Tutup Kas')),
            ],
          ),
          content: Text(submitError ?? 'Terjadi kesalahan saat menyimpan data.'),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(backgroundColor: kBrandBlue, foregroundColor: Colors.white),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      return;
    }

    // Cetak struk tutup kas jika printer terhubung
    await _printReconciliationReceipt(resultData);

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text('Tutup Kas Berhasil'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kas Seharusnya: ${formatRupiah(_expectedCash)}'),
            Text('Uang Fisik: ${formatRupiah(_actualCash!)}'),
            const SizedBox(height: 8),
            Text(
              'Selisih: ${_difference == 0 ? "PAS" : (_difference! > 0 ? "+${formatRupiah(_difference!)} (LEBIH)" : "-${formatRupiah(_difference!.abs())} (KURANG)")}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _difference == 0 ? Colors.green : (_difference! > 0 ? Colors.blue : Colors.red),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context); // kembali ke POS
            },
            style: ElevatedButton.styleFrom(backgroundColor: kBrandBlue, foregroundColor: Colors.white),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }

  Future<void> _printReconciliationReceipt(Map<String, dynamic>? data) async {
    try {
      final isConnected = await widget.printer.isConnected;
      if (isConnected != true) return;

      final storeName = data?['store_name'] ?? widget.receiptSettings.store;
      final now = DateTime.now();
      final timeStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      widget.printer.printCustom(storeName.toUpperCase(), 2, 1);
      widget.printer.printCustom('LAPORAN TUTUP KASIR', 1, 1);
      widget.printer.printCustom('--------------------------------', 1, 1);
      widget.printer.printLeftRight('Waktu:', timeStr, 1);
      widget.printer.printLeftRight('Kasir:', widget.kasirName, 1);
      widget.printer.printLeftRight('Shift:', _shiftName, 1);
      widget.printer.printCustom('--------------------------------', 1, 1);

      widget.printer.printLeftRight('Modal Awal:', formatRupiah(_startingCash), 1);
      widget.printer.printLeftRight('Penjualan Tunai (+):', formatRupiah(_cashSales), 1);
      widget.printer.printLeftRight('Pengeluaran (-):', formatRupiah(_cashExpenses), 1);
      widget.printer.printCustom('--------------------------------', 1, 1);
      widget.printer.printLeftRight('Kas Seharusnya:', formatRupiah(_expectedCash), 1);
      widget.printer.printLeftRight('Uang Fisik Laci:', formatRupiah(_actualCash!), 1);
      widget.printer.printCustom('--------------------------------', 1, 1);

      final diff = _difference ?? 0.0;
      final diffLabel = diff == 0 ? 'PAS (Rp 0)' : (diff > 0 ? '+${formatRupiah(diff)} (LEBIH)' : '-${formatRupiah(diff.abs())} (KURANG)');
      widget.printer.printLeftRight('SELISIH:', diffLabel, 1);
      widget.printer.printCustom('--------------------------------', 1, 1);
      widget.printer.printLeftRight('Non-Tunai (QRIS):', formatRupiah(_qrisSales), 1);
      widget.printer.printLeftRight('Total Transaksi:', '$_totalTransactions Struk', 1);

      if (_notesController.text.trim().isNotEmpty) {
        widget.printer.printCustom('Catatan: ${_notesController.text.trim()}', 1, 0);
      }

      widget.printer.printNewLine();
      widget.printer.printLeftRight('Kasir,', 'Supervisor,', 1);
      widget.printer.printNewLine();
      widget.printer.printNewLine();
      widget.printer.printLeftRight('(${widget.kasirName})', '(...............)', 1);

      for (int i = 0; i < widget.receiptSettings.feedLines; i++) {
        widget.printer.printNewLine();
      }
      if (widget.receiptSettings.autoCut) {
        widget.printer.paperCut();
      }
    } catch (_) {
      // Abaikan kegagalan printer agar proses tutup kas tetap selesai.
    }
  }

  @override
  Widget build(BuildContext context) {
    final diff = _difference;

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Rekonsiliasi (Tutup Kas)'),
        backgroundColor: kBrandBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: (_loading || _submitting) ? null : _fetchSummary,
          ),
        ],
      ),
      bottomNavigationBar: widget.onNavigateTab == null
          ? null
          : FloatingNavBar(
              currentTab: AppNavTab.reconciliation,
              onTabSelected: (tab) => widget.onNavigateTab!(context, tab),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              color: kBrandBlue,
              onRefresh: _fetchSummary,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                children: [
                  if (_summaryError != null) ...[
                    Card(
                      elevation: 0,
                      color: Colors.red.shade50,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: Colors.red.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.cloud_off, color: Colors.red.shade700, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _summaryError!,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.red.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: _fetchSummary,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Coba Lagi'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red.shade800,
                                  side: BorderSide(color: Colors.red.shade300),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  // Info Otomatis Penjualan Shift
                Card(
                  elevation: 0,
                  color: Colors.grey.shade50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Transaksi Hari Ini (Sistem)',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            Text(
                              '$_totalTransactions Transaksi',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Penjualan Tunai (+):', style: TextStyle(fontSize: 13)),
                            Text(
                              formatRupiah(_cashSales),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Pengeluaran Kasir (-):', style: TextStyle(fontSize: 13)),
                            Text(
                              formatRupiah(_cashExpenses),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Penjualan QRIS (Bank):', style: TextStyle(fontSize: 13, color: Colors.blueGrey)),
                            Text(
                              formatRupiah(_qrisSales),
                              style: const TextStyle(color: Colors.blue),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Pilihan Shift
                DropdownButtonFormField<String>(
                  initialValue: _shiftName,
                  decoration: InputDecoration(
                    labelText: 'Pilih Shift',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _shifts.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _shiftName = v);
                  },
                ),
                const SizedBox(height: 14),

                // Modal Awal
                TextField(
                  controller: _startingCashController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    ThousandsSeparatorInputFormatter(),
                  ],
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    labelText: 'Modal Awal Kasir (Uang Kembalian Laci)',
                    helperText: 'Uang receh pecahan di laci saat buka shift',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),

                // Kas Seharusnya Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Kas Seharusnya di Laci', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.green)),
                            Text('(Modal + Tunai - Pengeluaran)', style: TextStyle(fontSize: 10, color: Colors.black54)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          formatRupiah(_expectedCash),
                          textAlign: TextAlign.end,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.green.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Uang Fisik Di Laci
                TextField(
                  controller: _actualCashController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    ThousandsSeparatorInputFormatter(),
                  ],
                  autofocus: true,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    labelText: 'Uang Fisik Dihitung di Laci *',
                    helperText: 'Hitung lembar & koin uang nyata di laci kasir',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),

                // Selisih Banner
                if (diff != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: diff == 0 ? Colors.green.shade50 : (diff > 0 ? Colors.blue.shade50 : Colors.red.shade50),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: diff == 0 ? Colors.green.shade300 : (diff > 0 ? Colors.blue.shade300 : Colors.red.shade300),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Status Selisih:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: diff == 0 ? Colors.green.shade900 : (diff > 0 ? Colors.blue.shade900 : Colors.red.shade900),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            diff == 0
                                ? 'PAS (Rp 0)'
                                : (diff > 0 ? '+${formatRupiah(diff)} (LEBIH)' : '-${formatRupiah(diff.abs())} (KURANG)'),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: diff == 0 ? Colors.green.shade900 : (diff > 0 ? Colors.blue.shade900 : Colors.red.shade900),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Catatan
                TextField(
                  controller: _notesController,
                  decoration: InputDecoration(
                    labelText: 'Catatan Kasir (Opsional)',
                    hintText: 'Alasan jika ada selisih uang...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),

                // Info Status Printer Bluetooth (non-blocking)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _printerConnected ? Colors.green.shade50 : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _printerConnected ? Colors.green.shade200 : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _printerConnected ? Icons.print_rounded : Icons.print_disabled_outlined,
                        size: 18,
                        color: _printerConnected ? Colors.green.shade700 : Colors.blueGrey.shade600,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _printerConnected
                              ? 'Printer terhubung — Struk tutup kas akan dicetak otomatis.'
                              : 'Printer tidak terhubung — Tutup kas tetap bisa disimpan tanpa cetak struk.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _printerConnected ? Colors.green.shade900 : Colors.blueGrey.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (!_printerConnected && widget.onNavigateTab != null) ...[
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: () => widget.onNavigateTab!(context, AppNavTab.settings),
                          style: TextButton.styleFrom(
                            foregroundColor: kBrandBlue,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                          ),
                          child: const Text('Setting'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Tombol Simpan
                ElevatedButton.icon(
                  onPressed: (_submitting || _summaryError != null) ? null : _submitAndPrint,
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(_printerConnected ? Icons.print : Icons.save_rounded),
                  label: Text(
                    _submitting
                        ? 'Menyimpan...'
                        : (_printerConnected ? 'Simpan & Cetak Struk Tutup Kas' : 'Simpan Tutup Kas'),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kBrandBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
    );
  }
}
