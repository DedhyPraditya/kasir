import 'dart:io';

import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'about_page.dart';
import 'app_toast.dart';
import 'brand_colors.dart';
import 'floating_nav_bar.dart';
import 'login_page.dart';
import 'offline_store.dart';
import 'receipt_settings.dart';

typedef PrinterStateSnapshot = ({
  List<BluetoothDevice> devices,
  BluetoothDevice? selectedDevice,
  bool connected,
  String status,
});

class SettingsPage extends StatefulWidget {
  final String kasirName;
  final bool isOnline;
  final int pendingOrderCount;
  final ReceiptSettings receiptSettings;
  final PrinterStateSnapshot Function() getPrinterState;
  final Future<void> Function() onRefreshDevices;
  final void Function(BluetoothDevice? device) onSelectDevice;
  final Future<void> Function() onConnectPrinter;
  final Future<void> Function() onDisconnectPrinter;
  final Future<ReceiptSettings> Function() onRefreshReceiptSettings;
  final Future<void> Function() onSyncPendingOrders;
  final void Function(BuildContext context, AppNavTab tab)? onNavigateTab;

  const SettingsPage({
    super.key,
    required this.kasirName,
    required this.isOnline,
    required this.pendingOrderCount,
    required this.receiptSettings,
    required this.getPrinterState,
    required this.onRefreshDevices,
    required this.onSelectDevice,
    required this.onConnectPrinter,
    required this.onDisconnectPrinter,
    required this.onRefreshReceiptSettings,
    required this.onSyncPendingOrders,
    this.onNavigateTab,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _qrisOfflinePath;
  bool _refreshingDevices = false;
  bool _connectingPrinter = false;
  bool _refreshingReceipt = false;
  bool _syncingOrders = false;
  int _pendingExpenseCount = 0;
  String _appVersion = '';
  late ReceiptSettings _receiptSettings;

  @override
  void initState() {
    super.initState();
    _receiptSettings = widget.receiptSettings;
    _loadLocalSettings();
  }

  Future<void> _loadLocalSettings() async {
    final qrisPath = await OfflineStore.getDefaultQrisImagePath();
    final pendingExpenses = await OfflineStore.getPendingExpenses();
    String versionText = '';
    try {
      final info = await PackageInfo.fromPlatform();
      versionText = 'v${info.version} (build ${info.buildNumber})';
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _qrisOfflinePath = qrisPath;
      _pendingExpenseCount = pendingExpenses.length;
      _appVersion = versionText;
    });
  }

  Future<void> _pickDefaultQrisImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;

    final appDir = await getApplicationDocumentsDirectory();
    final savedPath = '${appDir.path}/default_qris_offline.jpg';
    await File(picked.path).copy(savedPath);
    await OfflineStore.saveDefaultQrisImagePath(savedPath);

    if (!mounted) return;
    setState(() => _qrisOfflinePath = savedPath);
    showAppToast(
      context,
      'QRIS offline default berhasil disimpan.',
      type: AppToastType.success,
    );
  }

  Future<void> _removeDefaultQrisImage() async {
    await OfflineStore.clearDefaultQrisImage();
    if (!mounted) return;
    setState(() => _qrisOfflinePath = null);
    showAppToast(context, 'QRIS offline default dihapus.');
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Keluar'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari akun kasir ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await OfflineStore.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: kBrandBlue, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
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

  @override
  Widget build(BuildContext context) {
    final printer = widget.getPrinterState();
    final totalPending = widget.pendingOrderCount + _pendingExpenseCount;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(title: const Text('Pengaturan')),
      bottomNavigationBar: widget.onNavigateTab == null
          ? null
          : FloatingNavBar(
              currentTab: AppNavTab.settings,
              onTabSelected: (tab) => widget.onNavigateTab!(context, tab),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          // 1. Akun & Status Koneksi
          _sectionCard(
            icon: Icons.person_outline,
            title: 'Akun & Koneksi',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: widget.isOnline
                    ? Colors.green.shade100
                    : Colors.orange.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                widget.isOnline ? 'Online' : 'Offline',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: widget.isOnline
                      ? Colors.green.shade800
                      : Colors.orange.shade900,
                ),
              ),
            ),
            children: [
              _infoRow('Kasir Aktif', widget.kasirName),
              _infoRow(
                'Antrean Sync',
                totalPending == 0
                    ? 'Semua data tersinkron'
                    : '${widget.pendingOrderCount} order, $_pendingExpenseCount pengeluaran',
              ),
              if (widget.isOnline && widget.pendingOrderCount > 0) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _syncingOrders
                      ? null
                      : () async {
                          setState(() => _syncingOrders = true);
                          await widget.onSyncPendingOrders();
                          if (mounted) {
                            setState(() => _syncingOrders = false);
                          }
                        },
                  icon: _syncingOrders
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: Text(
                    _syncingOrders ? 'Menyinkronkan...' : 'Sync Sekarang',
                  ),
                ),
              ],
            ],
          ),

          // 2. Printer Bluetooth
          _sectionCard(
            icon: Icons.print_rounded,
            title: 'Printer Bluetooth',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: printer.connected
                    ? Colors.green.shade100
                    : Colors.orange.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                printer.connected ? 'Terkoneksi' : 'Belum Terhubung',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: printer.connected
                      ? Colors.green.shade800
                      : Colors.orange.shade900,
                ),
              ),
            ),
            children: [
              if (printer.devices.isEmpty)
                Text(
                  'Belum ada printer terdeteksi. Pastikan Bluetooth aktif lalu tekan Refresh.',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                )
              else
                DropdownButtonFormField<BluetoothDevice>(
                  key: ValueKey(
                    '${printer.devices.length}_${printer.selectedDevice?.address}',
                  ),
                  initialValue: printer.devices.contains(printer.selectedDevice)
                      ? printer.selectedDevice
                      : null,
                  isExpanded: true,
                  items: printer.devices
                      .map(
                        (device) => DropdownMenuItem<BluetoothDevice>(
                          value: device,
                          child: Text(
                            device.name ?? device.address ?? 'Unknown',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (device) {
                    widget.onSelectDevice(device);
                    setState(() {});
                  },
                  decoration: const InputDecoration(labelText: 'Pilih Printer'),
                ),
              if (printer.status.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  printer.status,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _refreshingDevices
                          ? null
                          : () async {
                              setState(() => _refreshingDevices = true);
                              await widget.onRefreshDevices();
                              if (mounted) {
                                setState(() => _refreshingDevices = false);
                              }
                            },
                      icon: _refreshingDevices
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh, size: 18),
                      label: const Text('Refresh'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed:
                          (printer.selectedDevice == null || _connectingPrinter)
                          ? null
                          : () async {
                              setState(() => _connectingPrinter = true);
                              if (printer.connected) {
                                await widget.onDisconnectPrinter();
                              } else {
                                await widget.onConnectPrinter();
                              }
                              if (mounted) {
                                setState(() => _connectingPrinter = false);
                              }
                            },
                      icon: _connectingPrinter
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              printer.connected
                                  ? Icons.link_off
                                  : Icons.bluetooth_connected,
                              size: 18,
                            ),
                      label: Text(printer.connected ? 'Disconnect' : 'Connect'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: printer.connected
                            ? Colors.red.shade600
                            : kBrandBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // 3. QRIS Offline Default
          _sectionCard(
            icon: Icons.qr_code_2,
            title: 'QRIS Offline (Default)',
            children: [
              const Text(
                'Ditampilkan saat kasir memilih QRIS tanpa internet. Nominal tidak otomatis, jadi konfirmasi manual ke pelanggan.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 12),
              if (_qrisOfflinePath != null) ...[
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Image.file(
                      File(_qrisOfflinePath!),
                      width: 150,
                      height: 150,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(
                      _qrisOfflinePath == null
                          ? 'Pilih Gambar'
                          : 'Ganti Gambar',
                    ),
                    onPressed: _pickDefaultQrisImage,
                  ),
                  if (_qrisOfflinePath != null)
                    TextButton.icon(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'Hapus',
                        style: TextStyle(color: Colors.red),
                      ),
                      onPressed: _removeDefaultQrisImage,
                    ),
                ],
              ),
            ],
          ),

          // 4. Pengaturan Struk
          _sectionCard(
            icon: Icons.receipt_long_outlined,
            title: 'Pengaturan Struk (Web)',
            trailing: TextButton.icon(
              onPressed: _refreshingReceipt
                  ? null
                  : () async {
                      setState(() => _refreshingReceipt = true);
                      final latest = await widget.onRefreshReceiptSettings();
                      if (!mounted) return;
                      setState(() {
                        _receiptSettings = latest;
                        _refreshingReceipt = false;
                      });
                      showAppToast(
                        this.context,
                        'Pengaturan struk diperbarui.',
                        type: AppToastType.success,
                      );
                    },
              icon: _refreshingReceipt
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync, size: 16),
              label: const Text('Sinkron'),
            ),
            children: [
              _infoRow('Nama Toko', _receiptSettings.store),
              _infoRow(
                'Header',
                _receiptSettings.header.isEmpty
                    ? '-'
                    : _receiptSettings.header.join(' | '),
              ),
              _infoRow(
                'Footer',
                _receiptSettings.footer.isEmpty
                    ? '-'
                    : _receiptSettings.footer.join(' | '),
              ),
              _infoRow('Sisa Kertas', '${_receiptSettings.feedLines} baris'),
              _infoRow(
                'Auto Cut',
                _receiptSettings.autoCut ? 'Aktif' : 'Nonaktif',
              ),
            ],
          ),

          // 5. Tentang Aplikasi
          ValueListenableBuilder<bool>(
            valueListenable: OfflineStore.hasUnreadChangelog,
            builder: (context, hasUnreadUpdate, _) {
              return Card(
                margin: const EdgeInsets.only(bottom: 18),
                elevation: 0,
                color: hasUnreadUpdate
                    ? Colors.red.shade50.withValues(alpha: 0.45)
                    : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: hasUnreadUpdate
                        ? Colors.red.shade200
                        : Colors.grey.shade200,
                  ),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  leading: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.info_outline, color: kBrandBlue),
                      if (hasUnreadUpdate)
                        Positioned(
                          top: -2,
                          right: -3,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: Colors.redAccent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  title: const Text(
                    'Tentang Aplikasi',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: hasUnreadUpdate
                      ? Text(
                          'Pembaruan terbaru v$kLatestChangelogVersion — Ketuk untuk melihat',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        )
                      : (_appVersion.isEmpty
                          ? null
                          : Text(
                              _appVersion,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            )),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasUnreadUpdate) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Baru',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            AboutPage(onNavigateTab: widget.onNavigateTab),
                      ),
                    );
                  },
                ),
              );
            },
          ),

          // 6. Keluar Akun
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.logout),
              label: const Text(
                'Keluar dari Akun',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
