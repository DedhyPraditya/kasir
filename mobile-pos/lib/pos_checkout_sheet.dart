import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'brand_colors.dart';
import 'currency_input_formatter.dart';
import 'offline_store.dart';

typedef CheckoutResult = ({
  String customerName,
  String paymentMethod,
  String amountPaid,
  String orderType,
  double deliveryFee,
});

class CheckoutSheet extends StatefulWidget {
  final String backendUrl;
  final double total;
  final int itemCount;
  final bool isOnline;
  final Map<String, String> apiHeaders;

  const CheckoutSheet({
    super.key,
    required this.backendUrl,
    required this.total,
    required this.itemCount,
    required this.isOnline,
    required this.apiHeaders,
  });

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  final _customerController = TextEditingController();
  final _amountController = TextEditingController();
  final _deliveryFeeController = TextEditingController();

  String _paymentMethod = 'cash';
  String _orderType = 'dine_in';
  String? _cashError;
  String? _deliveryFeeError;
  String? _qrisBase64;
  bool _qrisLoading = false;
  String? _qrisError;
  String? _qrisOfflineImagePath;

  @override
  void dispose() {
    _customerController.dispose();
    _amountController.dispose();
    _deliveryFeeController.dispose();
    super.dispose();
  }

  int get _amountPaidValue {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  double get _deliveryFeeValue {
    if (_orderType != 'delivery') return 0.0;
    final digits = _deliveryFeeController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return (int.tryParse(digits) ?? 0).toDouble();
  }

  double get _effectiveTotal => widget.total + _deliveryFeeValue;

  Future<void> _loadQrisImage() async {
    if (!widget.isOnline) {
      final path = await OfflineStore.getDefaultQrisImagePath();
      if (!mounted) return;
      setState(() {
        _qrisOfflineImagePath = path;
        _qrisBase64 = null;
        _qrisError = null;
        _qrisLoading = false;
      });
      return;
    }

    setState(() {
      _qrisLoading = true;
      _qrisError = null;
      _qrisOfflineImagePath = null;
    });

    try {
      final response = await http
          .get(
            Uri.parse(
              '${widget.backendUrl}/qris/dynamic?amount=${_effectiveTotal.round()}',
            ),
            headers: widget.apiHeaders,
          )
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        setState(() {
          _qrisBase64 = body['qr_base64'] as String?;
          _qrisLoading = false;
        });
      } else {
        setState(() {
          _qrisError = 'Gagal memuat QRIS (${response.statusCode})';
          _qrisLoading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _qrisError = 'Gagal memuat QRIS. Periksa koneksi lalu coba lagi.';
        _qrisLoading = false;
      });
    }
  }

  void _setQuickCash(int amount) {
    final formatted = formatThousands(amount);
    setState(() {
      _amountController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
      _cashError = null;
    });
  }

  void _submit() {
    if (_orderType == 'delivery' && _deliveryFeeController.text.trim().isEmpty) {
      setState(() {
        _deliveryFeeError = 'Masukkan nominal ongkos kirim.';
      });
      return;
    }

    final paid = _amountPaidValue;
    if (_paymentMethod == 'cash' && paid < _effectiveTotal) {
      setState(() {
        _cashError = paid == 0
            ? 'Masukkan nominal uang tunai.'
            : 'Nominal kurang ${formatRupiah(_effectiveTotal - paid)}.';
      });
      return;
    }

    final customer = _customerController.text.trim().isEmpty
        ? 'Umum'
        : _customerController.text.trim();

    Navigator.of(context).pop((
      customerName: customer,
      paymentMethod: _paymentMethod,
      amountPaid: paid.toString(),
      orderType: _orderType,
      deliveryFee: _deliveryFeeValue,
    ));
  }

  Widget _buildOrderTypeOption({
    required String value,
    required IconData icon,
    required String label,
  }) {
    final selected = _orderType == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          setState(() {
            _orderType = value;
            if (value != 'delivery') {
              _deliveryFeeController.clear();
              _deliveryFeeError = null;
            }
            _cashError = null;
          });
          if (_paymentMethod == 'qris') {
            _loadQrisImage();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? kBrandBlue.withValues(alpha: 0.1)
                : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? kBrandBlue : Colors.grey.shade300,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? kBrandBlue : Colors.grey.shade700,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: selected ? kBrandBlue : Colors.grey.shade800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMethodOption({
    required String value,
    required IconData icon,
    required String label,
    VoidCallback? onSelect,
  }) {
    final selected = _paymentMethod == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() {
            _paymentMethod = value;
            if (value == 'qris') _cashError = null;
          });
          onSelect?.call();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: selected
                ? kBrandBlue.withValues(alpha: 0.1)
                : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? kBrandBlue : Colors.grey.shade300,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? kBrandBlue : Colors.grey.shade700,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: selected ? kBrandBlue : Colors.grey.shade800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paid = _amountPaidValue;
    final totalWithDelivery = _effectiveTotal;
    final isShort = paid > 0 && paid < totalWithDelivery;
    final shortfall = totalWithDelivery - paid;
    final change = paid >= totalWithDelivery ? paid - totalWithDelivery : 0.0;

    final quickAmounts = [
      10000,
      20000,
      50000,
      100000,
      200000,
    ].where((a) => a > totalWithDelivery).take(4).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Pembayaran',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: kBrandBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kBrandBlue.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Tagihan (${widget.itemCount} item)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: kBrandBlueDeep,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatRupiah(totalWithDelivery),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: kBrandBlue,
                    ),
                  ),
                  if (_deliveryFeeValue > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Menu ${formatRupiah(widget.total)} + Ongkir ${formatRupiah(_deliveryFeeValue)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: kBrandBlueDeep,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _customerController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Nama pelanggan (opsional)',
                hintText: 'Kosongkan untuk Umum',
                prefixIcon: const Icon(Icons.person_outline),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Tipe Pesanan',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildOrderTypeOption(
                  value: 'dine_in',
                  icon: Icons.local_cafe_outlined,
                  label: 'Minum di Tempat',
                ),
                const SizedBox(width: 8),
                _buildOrderTypeOption(
                  value: 'take_away',
                  icon: Icons.shopping_bag_outlined,
                  label: 'Take Away',
                ),
                const SizedBox(width: 8),
                _buildOrderTypeOption(
                  value: 'delivery',
                  icon: Icons.delivery_dining_outlined,
                  label: 'Delivery',
                ),
              ],
            ),
            if (_orderType == 'delivery') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _deliveryFeeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  ThousandsSeparatorInputFormatter(),
                ],
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  labelText: 'Ongkos Kirim',
                  hintText: '0',
                  errorText: _deliveryFeeError,
                  prefixIcon: const Icon(Icons.local_shipping_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (_) {
                  setState(() {
                    _deliveryFeeError = null;
                    _cashError = null;
                  });
                  if (_paymentMethod == 'qris') {
                    _loadQrisImage();
                  }
                },
              ),
            ],
            const SizedBox(height: 14),
            const Text(
              'Metode Pembayaran',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildMethodOption(
                  value: 'cash',
                  icon: Icons.payments_outlined,
                  label: 'Tunai',
                ),
                const SizedBox(width: 10),
                _buildMethodOption(
                  value: 'qris',
                  icon: Icons.qr_code_2,
                  label: 'QRIS',
                  onSelect: _loadQrisImage,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_paymentMethod == 'cash') ...[
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  ThousandsSeparatorInputFormatter(),
                ],
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  labelText: 'Nominal Uang (Tunai)',
                  errorText: _cashError,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (_) {
                  setState(() {
                    _cashError = null;
                  });
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text(
                      'Uang Pas',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kBrandBlue,
                      ),
                    ),
                    backgroundColor: kBrandBlue.withValues(alpha: 0.08),
                    side: BorderSide(color: kBrandBlue.withValues(alpha: 0.3)),
                    onPressed: () => _setQuickCash(totalWithDelivery.round()),
                  ),
                  ...quickAmounts.map(
                    (amount) => ActionChip(
                      label: Text(
                        formatRupiah(amount),
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () => _setQuickCash(amount),
                    ),
                  ),
                ],
              ),
              if (paid > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isShort ? Colors.red.shade50 : Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isShort
                          ? Colors.red.shade200
                          : Colors.green.shade200,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isShort ? 'Uang Kurang:' : 'Kembalian:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: isShort
                              ? Colors.red.shade700
                              : Colors.green.shade800,
                        ),
                      ),
                      Text(
                        formatRupiah(isShort ? shortfall : change),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isShort
                              ? Colors.red.shade700
                              : Colors.green.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            if (_paymentMethod == 'qris')
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    if (_qrisLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: CircularProgressIndicator(),
                      )
                    else if (!widget.isOnline)
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.cloud_off,
                                  size: 14,
                                  color: Colors.orange.shade800,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Mode Offline',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.orange.shade800,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (_qrisOfflineImagePath != null) ...[
                            Image.file(
                              File(_qrisOfflineImagePath!),
                              width: 210,
                              height: 210,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'QRIS statis (nominal tidak otomatis) - konfirmasi manual nominal ke pelanggan.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          ] else ...[
                            Icon(
                              Icons.qr_code_2,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'QRIS offline belum diatur. Buka menu Setting untuk mengunggah QRIS default, atau gunakan Tunai.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ],
                      )
                    else if (_qrisError != null)
                      Column(
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 48,
                            color: Colors.red.shade400,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _qrisError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.red),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _loadQrisImage,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      )
                    else if (_qrisBase64 != null)
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(color: Colors.black12, blurRadius: 4),
                          ],
                        ),
                        child: Image.memory(
                          base64Decode(_qrisBase64!),
                          width: 230,
                          height: 230,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      )
                    else
                      const Icon(
                        Icons.qr_code,
                        size: 64,
                        color: Colors.black54,
                      ),
                    if (_qrisBase64 == null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Silakan scan QRIS untuk membayar ${formatRupiah(totalWithDelivery)}.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: (_paymentMethod == 'qris' && _qrisLoading)
                        ? null
                        : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kBrandBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Bayar • ${formatRupiah(totalWithDelivery)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
