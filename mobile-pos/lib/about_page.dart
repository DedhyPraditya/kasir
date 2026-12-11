import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'brand_colors.dart';
import 'floating_nav_bar.dart';
import 'offline_store.dart';

String get kLatestChangelogVersion => _changelog.first.version;

class _ChangelogEntry {
  final String version;
  final String date;
  final List<String> points;

  const _ChangelogEntry({
    required this.version,
    required this.date,
    required this.points,
  });
}

const List<_ChangelogEntry> _changelog = [
  _ChangelogEntry(
    version: '1.7.4',
    date: '29 November 2026',
    points: [
      'Halaman Pengaturan Terpadu: Seluruh pengaturan printer Bluetooth, QRIS offline, informasi struk toko, tentang aplikasi, hingga keluar akun kini terkumpul rapi dalam satu halaman.',
      'Tampilan Lebih Bersih & Seragam: Format harga Rupiah, warna tema, dan notifikasi pesan kini tampil lebih rapi dan nyaman dilihat di seluruh layar.',
      'Penanda Info Pembaruan: Tanda merah pada menu Setting membantu Anda langsung mengetahui fitur dan penyempurnaan terbaru aplikasi.',
    ],
  ),
  _ChangelogEntry(
    version: '1.7.2',
    date: '29 November 2026',
    points: [
      'Riwayat Transaksi Lebih Informatif: Pantau ringkasan omzet harian (Tunai & QRIS), cari transaksi dengan cepat, dan ketuk kartu transaksi untuk melihat rincian menu serta topping lengkap.',
      'Riwayat Siap Offline: Catatan transaksi terakhir dan antrean transaksi offline tetap dapat dilihat meski koneksi internet sedang terputus.',
      'Berbagi Struk Lebih Mulus: Bagikan gambar struk ke pelanggan secara instan tanpa layar berkedip, lengkap dengan penanda proses cetak ulang.',
      'Pengeluaran & Tutup Kas Lebih Praktis: Nominal otomatis berformat pemisah ribuan agar bebas salah ketik, total pengeluaran menyesuaikan kategori pilihan, dan Tutup Kas tetap lancar disimpan meski tanpa printer Bluetooth.',
    ],
  ),
  _ChangelogEntry(
    version: '1.7.1',
    date: '29 November 2026',
    points: [
      'Layar Kasir Lebih Luas: Katalog menu tampil lebih lega dengan penanda jumlah pesanan di tiap produk serta tarik layar untuk menyegarkan daftar menu.',
      'Menu Navigasi Melayang: Pindah cepat antar halaman Kasir, Biaya, Tutup Kas, Riwayat, dan Setting lewat bilah menu melayang yang modern di setiap halaman.',
      'Proses Bayar Lebih Cepat: Layar pembayaran baru hadir dengan tombol nominal cepat (Uang Pas & pecahan uang), pemisah ribuan otomatis, serta pilihan Tunai dan QRIS yang makin jelas.',
      'Keranjang Lebih Praktis: Cek ringkasan belanja lewat bilah bawah cepat, ubah jumlah item sekali sentuh, dan kosongkan keranjang lebih mudah.',
    ],
  ),
  _ChangelogEntry(
    version: '1.7.0',
    date: '29 November 2026',
    points: [
      'Tutup Kas Lebih Aman & Akurat: Peringatan jelas saat koneksi bermasalah membantu memastikan laporan Tutup Kas selalu tersimpan dengan benar.',
      'Checkout Lebih Ringkas: Nama pelanggan kini bersifat opsional (otomatis tercatat sebagai Umum) dan status uang kurang langsung ditandai merah sebelum transaksi selesai.',
      'Masuk Aplikasi Lebih Nyaman: Halaman login kini dilengkapi tombol tampilkan password, pengecekan isian langsung di kolom, serta pesan error yang lebih mudah dipahami.',
    ],
  ),
  _ChangelogEntry(
    version: '1.6.4',
    date: '8 November 2026',
    points: [
      'Proteksi Anti-Bentrok Invoice Multi-Perangkat: Penambahan client_uuid dan kode unik 2 karakter (INV-YYYYMMDD-HHmmss-XX) agar transaksi dari beberapa HP di detik yang sama tidak bertabrakan.',
      'Peningkatan Keamanan & Keandalan Sinkronisasi: Menjamin tidak ada transaksi offline/online yang tertimpa atau tertahan di antrean.',
    ],
  ),
  _ChangelogEntry(
    version: '1.6.3',
    date: '7 November 2026',
    points: [
      'Format Nomor Invoice Jam-Menit-Detik: Nomor invoice baru INV-YYYYMMDD-HHmmss sesuai waktu riil transaksi kasir tanpa karakter acak.',
      'Akurasi Struk & Pencatatan: Nomor invoice dan jam transaksi sepenuhnya presisi hingga satuan detik.',
    ],
  ),
  _ChangelogEntry(
    version: '1.6.2',
    date: '7 November 2026',
    points: [
      'Akurasi Waktu Transaksi Offline: Memastikan tanggal & jam transaksi kasir offline tercatat sesuai waktu riil struk dibuat, bukan saat HP baru tersambung internet.',
      'Peningkatan Sinkronisasi Data: Payload order offline menyertakan timestamp akurat untuk menjaga integritas laporan harian.',
    ],
  ),
  _ChangelogEntry(
    version: '1.6.1',
    date: '25 Oktober 2026',
    points: [
      'Rekonsiliasi Kasir (Tutup Kas): Menu baru di bilah navigasi bawah untuk menghitung uang laci vs sistem, deteksi selisih otomatis, dan cetak struk tutup kas.',
      'Peningkatan Navigasi Bawah: Tombol Tutup Kas mudah diakses di samping menu Pengeluaran dan Riwayat.',
      'Pembaruan Struk Thermal: Cetak laporan serah terima tutup kasir lengkap dengan kolom tanda tangan kasir dan supervisor.',
    ],
  ),
  _ChangelogEntry(
    version: '1.6.0',
    date: '24 Oktober 2026',
    points: [
      'Fitur Catat Pengeluaran Toko: Menu baru di navigasi bawah untuk mencatat pengeluaran operasional langsung dari aplikasi kasir.',
      'Dukungan Offline Pengeluaran: Catatan pengeluaran otomatis tersimpan di HP saat tanpa internet dan tersinkron ke server begitu online.',
      'Rekap Pengeluaran & Filter Kategori: Pantau total pengeluaran harian dan filter kategori (Operasional, Bahan Baku, Utilitas, dll).',
    ],
  ),
  _ChangelogEntry(
    version: '1.5.6',
    date: '9 Oktober 2026',
    points: [
      'Pills Filter Kategori: Tab kategori horizontal di atas daftar menu (Semua, Makanan, Minuman, dll.) beserta jumlah item.',
      'Pencarian Terfokus: Kolom pencarian otomatis memfilter menu khusus dalam kategori yang sedang aktif.',
      'Offline Support: Kategori menu tersimpan di cache lokal sehingga tetap bisa difilter saat offline.',
      'Tampilan Empty State: Tombol "Reset Filter" jika menu yang dicari tidak ditemukan di kategori terpilih.',
      'Peningkatan stabilitas layout kasir dan navigasi bawah.',
    ],
  ),
  _ChangelogEntry(
    version: '1.5.5',
    date: '9 Oktober 2026',
    points: [
      'Pencarian Menu Produk: Fitur pencarian cepat nama menu langsung pada layar kasir.',
      'Scrolling Produk: Perbaikan scrolling pada daftar produk menu agar lebih lancar dan responsif.',
    ],
  ),
  _ChangelogEntry(
    version: '1.5.4',
    date: '9 Oktober 2026',
    points: [
      'Pembaruan logo dan ikon resmi aplikasi deo\'ku.',
    ],
  ),
  _ChangelogEntry(
    version: '1.5.3',
    date: '30 September 2026',
    points: [
      'Branding baru aplikasi menjadi deo\'ku (nama dan identitas aplikasi).',
      'Penyelarasan warna tema utama menjadi biru elegan senada dengan versi web.',
    ],
  ),
  _ChangelogEntry(
    version: '1.5.2',
    date: '27 September 2026',
    points: [
      'No, Tgl, Kasir, dan Pelanggan di struk kini rata kanan, rapi seperti baris TOTAL.',
    ],
  ),
  _ChangelogEntry(
    version: '1.5.1',
    date: '27 September 2026',
    points: [
      'Nama toko, header, dan footer struk mengikuti pengaturan di web.',
      'Sisa kertas kosong di bawah struk lebih pendek dan bisa diatur dari web.',
      'Potong kertas otomatis hanya untuk printer yang punya pemotong.',
      'Struk dari Riwayat ditandai "CETAK ULANG".',
    ],
  ),
  _ChangelogEntry(
    version: '1.5.0',
    date: '26 September 2026',
    points: [
      'QRIS Dinamis: nominal pembayaran otomatis terisi saat discan di m-banking & e-wallet (BCA, SeaBank, dll).',
      'Integrasi penuh payload QRIS dari server web.',
      'Peningkatan kualitas rendering QR code pada layar HP kasir.',
    ],
  ),
  _ChangelogEntry(
    version: '1.4.0',
    date: '9 Agustus 2026',
    points: [
      'Mode Offline: aplikasi tetap bisa dipakai transaksi tanpa internet — login tidak perlu diulang, menu produk & topping tersimpan otomatis.',
      'Antrian order offline otomatis tersinkron ke server begitu koneksi internet kembali, tanpa perlu aksi manual.',
      'Indikator status online/offline di layar utama, lengkap jumlah order yang masih menunggu sinkronisasi.',
      'QRIS tetap bisa dipakai saat offline memakai gambar QRIS default yang bisa diatur di menu Setting.',
    ],
  ),
  _ChangelogEntry(
    version: '1.3.0',
    date: '8 Agustus 2026',
    points: [
      'Opsi topping kini mengikuti kategori produk — kategori seperti Minuman bisa menyembunyikan pilihan topping secara otomatis.',
    ],
  ),
  _ChangelogEntry(
    version: '1.2.0',
    date: '8 Agustus 2026',
    points: [
      'QRIS Dynamic: nominal tagihan otomatis tersisip ke kode QR, pelanggan tinggal scan tanpa isi nominal manual.',
      'Admin bisa mengganti QRIS toko sendiri dari Dashboard Web (upload foto atau tempel string QRIS).',
    ],
  ),
];

class AboutPage extends StatefulWidget {
  final void Function(BuildContext context, AppNavTab tab)? onNavigateTab;

  const AboutPage({super.key, this.onNavigateTab});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  @override
  void initState() {
    super.initState();
    OfflineStore.markChangelogSeen(kLatestChangelogVersion);
  }

  @override
  Widget build(BuildContext context) {
    const themeColor = kBrandBlue;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: const Text('Tentang Aplikasi'),
        backgroundColor: themeColor,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: widget.onNavigateTab == null
          ? null
          : FloatingNavBar(
              currentTab: null,
              onTabSelected: (tab) => widget.onNavigateTab!(context, tab),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        children: [
          Center(
            child: Column(
              children: [
                Image.asset('assets/images/logo-apps.png', height: 96),
                const SizedBox(height: 4),
                FutureBuilder<PackageInfo>(
                  future: PackageInfo.fromPlatform(),
                  builder: (context, snapshot) {
                    final info = snapshot.data;
                    final label = info != null
                        ? 'Versi ${info.version} (build ${info.buildNumber})'
                        : 'Memuat versi...';
                    return Text(
                      label,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Pembaruan Terbaru',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...List.generate(_changelog.length, (index) {
            final entry = _changelog[index];
            final isLatest = index == 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: isLatest ? 2 : 0,
              color: isLatest ? themeColor.withValues(alpha: 0.06) : Colors.grey.shade50,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isLatest ? themeColor.withValues(alpha: 0.3) : Colors.grey.shade200,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'v${entry.version}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: isLatest ? themeColor : Colors.black87,
                          ),
                        ),
                        if (isLatest) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: themeColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Terbaru',
                              style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                        const Spacer(),
                        Text(
                          entry.date,
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...entry.points.map(
                      (point) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 5),
                              child: Icon(Icons.circle, size: 5, color: Colors.black45),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                point,
                                style: const TextStyle(fontSize: 13, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          Center(
            child: Text(
              "© deo'ku",
              style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}
