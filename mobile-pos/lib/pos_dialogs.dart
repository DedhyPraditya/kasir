import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_toast.dart';
import 'brand_colors.dart';
import 'currency_input_formatter.dart';
import 'pos_models.dart';

Future<({Variant? variant, List<Topping> toppings})?> showProductOptionsDialog(
  BuildContext context, {
  required Product product,
  required List<Topping> allToppings,
}) async {
  Variant? selectedVariant =
      product.variants.isNotEmpty ? product.variants.first : null;
  final selectedToppingIds = <String>{};
  final showToppings = product.allowTopping && allToppings.isNotEmpty;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          final basePrice = selectedVariant?.price ?? product.price;
          final toppingsTotal = allToppings
              .where((t) => selectedToppingIds.contains(t.id))
              .fold<double>(0, (sum, t) => sum + t.price);
          final liveUnitPrice = basePrice + toppingsTotal;

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Text(
              product.name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.variants.isNotEmpty) ...[
                    const Text(
                      'Pilih Varian',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<Variant>(
                      initialValue: selectedVariant,
                      isExpanded: true,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: product.variants
                          .map(
                            (variant) => DropdownMenuItem<Variant>(
                              value: variant,
                              child: Text(
                                '${variant.name} - ${formatRupiah(variant.price)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedVariant = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (showToppings) ...[
                    const Text(
                      'Topping Tambahan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...allToppings.map(
                      (topping) => CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: kBrandBlue,
                        title: Text(
                          '${topping.name} (+${formatRupiah(topping.price)})',
                          style: const TextStyle(fontSize: 13),
                        ),
                        value: selectedToppingIds.contains(topping.id),
                        onChanged: (checked) {
                          setDialogState(() {
                            if (checked == true) {
                              selectedToppingIds.add(topping.id);
                            } else {
                              selectedToppingIds.remove(topping.id);
                            }
                          });
                        },
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: kBrandBlue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Harga',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          formatRupiah(liveUnitPrice),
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
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Tambahkan'),
              ),
            ],
          );
        },
      );
    },
  );

  if (confirmed != true) return null;

  final chosenToppings = allToppings
      .where((topping) => selectedToppingIds.contains(topping.id))
      .toList();
  return (variant: selectedVariant, toppings: chosenToppings);
}

Future<void> showReceiptPreviewDialog(
  BuildContext context, {
  required List<ThermalLine> thermalLines,
  required Future<void> Function() onPrint,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.receipt_long, color: kBrandBlue),
            SizedBox(width: 8),
            Text('Preview Struk Belanja'),
          ],
        ),
        content: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAF8),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: thermalLines.map((line) {
                if (line.isLeftRight) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 0.5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          line.left!,
                          style: TextStyle(
                            fontFamily: 'Courier',
                            fontSize: line.bold ? 13 : 11,
                            fontWeight:
                                line.bold ? FontWeight.bold : FontWeight.normal,
                            letterSpacing: 0.3,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          line.right!,
                          style: TextStyle(
                            fontFamily: 'Courier',
                            fontSize: line.bold ? 13 : 11,
                            fontWeight:
                                line.bold ? FontWeight.bold : FontWeight.normal,
                            letterSpacing: 0.3,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                if (line.text.isEmpty) {
                  return const SizedBox(height: 6);
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 0.5),
                  child: Text(
                    line.text,
                    textAlign: line.align,
                    style: TextStyle(
                      fontFamily: 'Courier',
                      fontSize: line.large ? 15 : 11,
                      fontWeight:
                          line.bold ? FontWeight.bold : FontWeight.normal,
                      letterSpacing: 0.3,
                      color: line.text.startsWith('-')
                          ? Colors.grey.shade500
                          : Colors.black87,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal / Tutup'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.print),
            label: const Text('Cetak Ke Printer'),
            onPressed: () async {
              Navigator.of(context).pop();
              await onPrint();
            },
          ),
        ],
      );
    },
  );
}

Future<void> showAppUpdateDialog(
  BuildContext context, {
  required String currentAppVersion,
  required String latestVersion,
  required String downloadUrl,
  required String changelog,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.system_update, color: kBrandBlue),
            SizedBox(width: 8),
            Text('Update Tersedia'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Versi Baru: v$latestVersion (Versi Anda: v$currentAppVersion)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text(
              changelog,
              style: const TextStyle(fontSize: 12, color: Colors.black87),
            ),
            const SizedBox(height: 12),
            const Text(
              'Tekan "Update Sekarang" untuk mengunduh dan menginstal pembaruan.',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Nanti Saja'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Update Sekarang'),
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              final uri = Uri.parse(downloadUrl);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } else if (context.mounted) {
                showAppToast(
                  context,
                  'Gagal membuka link download update.',
                  type: AppToastType.error,
                );
              }
            },
          ),
        ],
      );
    },
  );
}

Future<void> showCheckoutSuccessDialog(
  BuildContext context, {
  required String invoiceNumber,
  required double subtotal,
  required String paymentMethod,
  required double amountPaid,
  required double change,
  required bool autoPrinted,
  String orderType = 'dine_in',
  double deliveryFee = 0,
  Future<void> Function()? onPreviewAndPrint,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 28),
            SizedBox(width: 8),
            Text('Transaksi Berhasil'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'No. Invoice: $invoiceNumber',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Total: ${formatRupiah(subtotal)}',
              style: const TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            Text('Tipe: ${orderTypeLabel(orderType)}'),
            if (deliveryFee > 0)
              Text('Ongkos Kirim: ${formatRupiah(deliveryFee)}'),
            Text('Metode: ${paymentMethod == 'cash' ? 'Tunai' : 'QRIS'}'),
            if (paymentMethod == 'cash') ...[
              Text('Uang Diterima: ${formatRupiah(amountPaid)}'),
              Text(
                'Kembalian: ${formatRupiah(change)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
            Divider(height: autoPrinted ? 16 : 24),
            if (autoPrinted)
              const Row(
                children: [
                  Icon(Icons.print, color: Colors.green, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'Struk sedang dicetak...',
                    style: TextStyle(color: Colors.green),
                  ),
                ],
              )
            else
              const Text(
                'Apakah Anda ingin mencetak struk belanja?',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
          ],
        ),
        actions: autoPrinted
            ? [
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Lanjutkan Transaksi'),
                ),
              ]
            : [
                OutlinedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tanpa Cetak'),
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.print),
                  label: const Text('Cetak Struk'),
                  onPressed: () async {
                    Navigator.of(dialogContext).pop();
                    if (onPreviewAndPrint != null) {
                      await onPreviewAndPrint();
                    }
                  },
                ),
              ],
      );
    },
  );
}
