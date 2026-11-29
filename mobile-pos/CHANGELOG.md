# Changelog - Mobile POS Nyemil Bebs

Semua perubahan pada aplikasi Mobile POS dicatat di file ini.

## [1.7.3] - 2026-11-29

### ⚙️ Halaman Pengaturan Terpadu & Tampilan Lebih Seragam
- **Halaman Pengaturan Terpadu**: Seluruh pengaturan printer Bluetooth, QRIS offline, informasi struk toko, tentang aplikasi, hingga keluar akun kini terkumpul rapi dalam satu halaman.
- **Tampilan Lebih Bersih & Seragam**: Format harga Rupiah, warna tema, dan notifikasi pesan kini tampil lebih rapi dan nyaman dilihat di seluruh layar.
- **Penanda Info Pembaruan**: Tanda merah pada menu Setting membantu Anda langsung mengetahui fitur dan penyempurnaan terbaru aplikasi.

## [1.7.2] - 2026-11-29

### 📊 Riwayat Lebih Lengkap, Pengeluaran & Tutup Kas Makin Praktis
- **Riwayat Transaksi Lebih Informatif**: Pantau ringkasan omzet harian (Tunai & QRIS), cari transaksi dengan cepat, dan ketuk kartu transaksi untuk melihat rincian menu serta topping lengkap.
- **Riwayat Siap Offline**: Catatan transaksi terakhir dan antrean transaksi offline tetap dapat dilihat meski koneksi internet sedang terputus.
- **Berbagi Struk Lebih Mulus**: Bagikan gambar struk ke pelanggan secara instan tanpa layar berkedip, lengkap dengan penanda proses cetak ulang.
- **Pengeluaran & Tutup Kas Lebih Praktis**: Nominal otomatis berformat pemisah ribuan agar bebas salah ketik, total pengeluaran menyesuaikan kategori pilihan, dan Tutup Kas tetap lancar disimpan meski tanpa printer Bluetooth.

## [1.7.1] - 2026-11-29

### ✨ Wajah Baru Layar Kasir & Navigasi Melayang
- **Layar Kasir Lebih Luas**: Katalog menu tampil lebih lega dengan penanda jumlah pesanan di tiap produk serta tarik layar untuk menyegarkan daftar menu.
- **Menu Navigasi Melayang**: Pindah cepat antar halaman Kasir, Biaya, Tutup Kas, Riwayat, dan Setting lewat bilah menu melayang yang modern di setiap halaman.
- **Proses Bayar Lebih Cepat**: Layar pembayaran baru hadir dengan tombol nominal cepat (Uang Pas & pecahan uang), pemisah ribuan otomatis, serta pilihan Tunai dan QRIS yang makin jelas.
- **Keranjang Lebih Praktis**: Cek ringkasan belanja lewat bilah bawah cepat, ubah jumlah item sekali sentuh, dan kosongkan keranjang lebih mudah.

## [1.7.0] - 2026-11-29

### 🛡️ Transaksi Lebih Aman, Cepat & Nyaman
- **Tutup Kas Lebih Aman & Akurat**: Peringatan jelas saat koneksi bermasalah membantu memastikan laporan Tutup Kas selalu tersimpan dengan benar.
- **Checkout Lebih Ringkas**: Nama pelanggan kini bersifat opsional (otomatis tercatat sebagai Umum) dan status uang kurang langsung ditandai merah sebelum transaksi selesai.
- **Masuk Aplikasi Lebih Nyaman**: Halaman login kini dilengkapi tombol tampilkan password, pengecekan isian langsung di kolom, serta pesan error yang lebih mudah dipahami.

## [1.6.4] - 2026-11-08

### 🛡️ Proteksi Anti-Bentrok Invoice & Keamanan Sinkronisasi
- **Kunci Idempotensi (`client_uuid`)**: Setiap transaksi dilengkapi UUID unik per perangkat sehingga sinkronisasi ulang saat sinyal putus-nyambung tidak pernah menimpa transaksi kasir lain.
- **Sufiks Anti-Tabrakan (`INV-YYYYMMDD-HHmmss-XX`)**: Menambahkan 2 karakter unik di belakang jam-menit-detik untuk mencegah bentrok nomor invoice saat beberapa kasir bertransaksi di detik yang sama.

## [1.6.3] - 2026-11-07

### 🧾 Format Nomor Invoice Jam-Menit-Detik (Presisi Waktu)
- **Format Invoice Riil**: Mengubah nomor invoice menjadi `INV-YYYYMMDD-HHmmss` (Tahun-Bulan-Tanggal-JamMenitDetik).
- **Hapus Karakter Acak**: Menghilangkan 4 digit/huruf acak sehingga nomor invoice sepenuhnya mencerminkan tanggal dan jam transaksi riil kasir.

## [1.6.2] - 2026-11-07

### ⏱️ Akurasi Waktu Transaksi Offline & Sinkronisasi
- **Timestamp Riil Kasir**: Menyertakan waktu pembuatan transaksi saat kasir dalam keadaan offline sehingga laporan pendapatan harian tidak menumpuk di jam sinkronisasi.
- **Integritas Data Laporan**: Menjaga keakuratan rekonsiliasi dan laporan laba-rugi sesuai tanggal belanja pelanggan.

## [1.6.1] - 2026-10-25

### 🔒 Rekonsiliasi Kasir (Tutup Kas) & Navigasi Bawah
- **Menu Tutup Kas**: Penambahan menu Tutup Kas langsung pada bilah navigasi bawah kasir HP untuk kemudahan akses di akhir shift.
- **Kalkulator & Deteksi Selisih**: Menghitung otomatis kas laci yang seharusnya ada (`Modal Awal + Penjualan Tunai - Pengeluaran`) dan membandingkannya dengan uang fisik di laci (Pas, Lebih, atau Kurang).
- **Cetak Struk Tutup Kas**: Cetak bukti serah terima kasir ke printer thermal Bluetooth lengkap dengan kolom tanda tangan kasir dan supervisor.

## [1.6.0] - 2026-10-24

### 💸 Pencatatan Pengeluaran Operasional Toko
- **Menu Pengeluaran**: Menu navigasi bawah baru di aplikasi mobile untuk mencatat transaksi pengeluaran operasional (Bahan Baku, Utilitas, Operasional, Gaji/Uang Makan, Lainnya).
- **Offline & Auto-Sync**: Pengeluaran tersimpan lokal di HP saat tanpa koneksi internet dan otomatis tersinkron ke server saat online.
- **Rekap Harian**: Total pengeluaran harian otomatis dihitung dan ditampilkan di aplikasi kasir.

## [1.5.6] - 2026-10-09

### 🏷️ Filter Kategori Produk & Pencarian Terfokus
- **Pills Filter Kategori**: Ditambahkan filter kategori secara horizontal di atas daftar menu produk (seperti pada tampilan web POS), lengkap dengan tombol "Semua" dan tiap kategori beserta jumlah produknya.
- **Pencarian Terfokus (Per-Kategori)**: Jika salah satu kategori dipilih (mis. Makanan atau Minuman), kolom pencarian akan otomatis memfilter produk khusus di dalam kategori tersebut untuk memperkecil dan mempercepat pencarian.
- **Dukungan Online & Offline**: Kategori produk otomatis tersimpan dalam cache lokal sehingga filter kategori tetap berfungsi penuh saat aplikasi dalam mode offline.
- **Empty State Interaktif**: Dilengkapi tombol "Reset Filter" jika menu yang dicari tidak ditemukan di kategori terpilih.

## [1.5.5] - 2026-10-09

### 🔍 Pencarian Menu & Performa Scroll
- **Pencarian Menu Produk**: Fitur pencarian cepat nama menu langsung pada layar kasir.
- **Scrolling Produk**: Optimasi scrolling pada daftar produk menu agar lebih lancar dan responsif.

## [1.5.4] - 2026-10-09

### 🎨 Pembaruan Aset Visual
- **Logo & Ikon**: Pembaruan aset visual dan ikon resmi untuk aplikasi deo'ku.

## [1.5.3] - 2026-09-30

### 🎨 Branding deo'ku
- **Logo, Ikon, Nama**: Aplikasi kini bernama deo'ku dengan logo dan ikon baru.
- **Warna Tema**: Disamakan dengan versi web (biru).

## [1.5.2] - 2026-09-27

### 🧾 Info Transaksi Rata Kanan
- **No, Tgl, Kasir, Pelanggan**: Label di kiri, isi rata kanan selebar kertas, sama seperti baris TOTAL dan Metode. Isi yang terlalu panjang (mis. nama pelanggan) turun ke baris berikutnya tetap rata kanan.
- Berlaku untuk cetak struk, cetak ulang dari Riwayat, dan pratinjau struk.

## [1.5.1] - 2026-09-27

### 🧾 Struk Mengikuti Pengaturan Web
- **Header & Footer dari Server**: Nama toko, alamat/telepon, dan ucapan di struk kini diambil dari menu Printer di web, tidak lagi tertulis tetap di aplikasi. Disimpan di HP sehingga tetap dipakai saat offline.
- **Sisa Kertas Lebih Pendek**: Jumlah baris kosong setelah footer mengikuti pengaturan "Sisa kertas di bawah struk" di web.
- **Potong Otomatis Opsional**: Perintah potong kertas hanya dikirim bila di web diaktifkan "Printer punya pemotong kertas otomatis" (sebelumnya selalu dikirim, membuat printer tanpa pemotong mendorong kertas terlalu jauh).
- **Cetak Ulang Ditandai**: Struk dari Riwayat diberi tanda `** CETAK ULANG **`, sama seperti di web.

## [1.5.0] - 2026-09-26

### 💳 QRIS Dinamis & Optimasi Tampilan
- **QRIS Dinamis Otomatis**: Nominal tagihan otomatis disematkan dan terbaca saat pelanggan scan QRIS melalui m-banking dan e-wallet (BCA, SeaBank, dll).
- **Integrasi Server Penuh**: Gambar dan payload QRIS diambil langsung secara dinamis dari pengaturan server web.
- **Peningkatan Kualitas Rendering QR**: Tampilan QR code dioptimalkan dengan kontainer kontras tinggi dan filter kualitas tinggi agar scan kamera HP pelanggan lebih cepat dan akurat.

## [1.4.0] - 2026-08-09

### 📴 Mode Offline & Auto-Sync
- **Login Persisten**: Sesi kasir tersimpan di HP, jadi app tidak minta login ulang tiap dibuka — bisa langsung dipakai walau tanpa internet.
- **Cache Menu Offline**: Daftar produk & topping terakhir yang berhasil dimuat disimpan lokal, tetap tampil saat tidak ada koneksi.
- **Antrian Order Offline**: Transaksi tetap bisa diproses & struk tetap tercetak saat offline. Order disimpan di antrian lokal dan otomatis dikirim ke server begitu koneksi kembali online.
- **Indikator Online/Offline**: Ikon status koneksi di AppBar, lengkap dengan badge jumlah order yang masih menunggu sinkronisasi (bisa ditekan untuk sinkron manual).
- **QRIS Offline (Default)**: Saat offline, kasir tetap bisa memilih QRIS — menampilkan gambar QRIS statis default yang bisa diatur admin/kasir dari menu Setting (nominal tidak otomatis, perlu konfirmasi manual ke pelanggan).

## [1.3.0] - 2026-08-08

### 🍰 Pilihan Topping Berdasarkan Kategori (Makanan vs Minuman)
- **Opsi Topping per Kategori**: Menambahkan pengatur `allow_topping` (Izinkan Topping) pada Kategori di Dashboard Admin.
- **Kategori Makanan (Food)**: Opsi topping aktif & ditampilkan di modal kasir web & mobile.
- **Kategori Minuman (Drink)**: Opsi topping disembunyikan secara otomatis pada tampilan kasir Web POS & Mobile POS.

## [1.2.0] - 2026-08-08

### 💳 QRIS Dynamic (Nominal Otomatis)
- **QRIS Statis → Dynamic**: Kode QRIS di kasir Mobile & Web kini otomatis menyisipkan nominal tagihan ke dalam kode QR (standar EMVCo), jadi pelanggan tidak perlu input manual nominal saat scan.
- **Kasir Mobile**: Saat memilih metode pembayaran QRIS, aplikasi mengambil kode QR dynamic langsung dari server sesuai total pesanan saat itu, lengkap dengan status loading & tombol "Coba lagi" jika gagal memuat.

### 🛠️ Pengaturan QRIS di Dashboard Admin (Web)
- **Ganti QRIS Sendiri**: Admin bisa upload foto/screenshot QRIS baru dari dashboard — otomatis dibaca & divalidasi tanpa perlu bantuan developer.
- **Tempel String QRIS**: Alternatif input manual (paste string EMV QRIS) untuk kasus foto QR sulit dibaca kamera.
- **Riwayat & Aktifkan Kembali**: QRIS yang pernah dipakai tersimpan sebagai riwayat, bisa diaktifkan lagi kapan saja (rollback) tanpa perlu upload ulang.

## [1.1.3] - 2026-08-05

### 🐛 Perbaikan Bug
- **Fix Tombol Update Gagal Dibuka**: Menambahkan deklarasi `<queries>` untuk scheme `https`/`http` di `AndroidManifest.xml` agar `url_launcher` dapat membuka link download di browser pada Android 11+ (Package Visibility).
- **Nama Aplikasi**: Mengubah nama aplikasi di launcher HP dari `mobile_pos` menjadi `Nyemil Bebs POS`.

## [1.1.2] - 2026-08-05

### 🐛 Perbaikan Bug
- **Fix Logo Login Tidak Tampil**: Memperbaiki path asset logo Nyemil Bebs dari `assets/logo.png` menjadi `assets/images/logo.png` setelah pemindahan folder untuk kebutuhan adaptive icon.

### 🔥 Firebase Integration
- **Firebase SDK**: Integrasi `firebase_core` & `firebase_messaging` untuk dukungan push notification di masa mendatang.
- **google-services.json**: File konfigurasi Firebase resmi terpasang di proyek Android.

## [1.1.1] - 2026-08-04

### 🎨 Tampilan & Branding (UI/UX)
- **Icon Aplikasi Baru**: Mengganti icon bawaan Flutter dengan logo resmi Nyemil Bebs (lengkap dengan adaptive icon Android).
- **Navigation Bar Bawah (BottomAppBar)**: Memindahkan navigasi utama ke bawah (Home, Riwayat, Setting).
- **Indikator Printer di AppBar**: Menambahkan lampu indikator status koneksi printer Bluetooth (🟢 Hijau = Terhubung, 🟠 Oranye = Terputus) di samping tombol Logout.
- **Pembersihan Layar**: Menghapus kartu peringatan kuning printer di halaman utama agar tampilan kasir lebih rapi.

### 📄 Riwayat Transaksi & Fitur Aksi
- **Halaman Penuh Riwayat (`HistoryPage`)**: Mengubah dialog popup lama menjadi halaman penuh terpisah dengan tampilan Card ringkas per transaksi.
- **Filter Khusus Hari Ini**: Riwayat transaksi difilter secara otomatis oleh API backend agar hanya menampilkan transaksi hari ini.
- **🖨️ Cetak Ulang Struk**: Menambahkan tombol "Print Ulang" pada tiap item riwayat untuk mencetak ulang struk ke printer Bluetooth.
- **📤 Share Struk (JPG)**: Menambahkan tombol "Share" untuk menghasilkan dan membagikan gambar struk belanja ke WhatsApp/media lain.

### 🧾 Preview Struk Thermal Presisi
- **Simulasi Printer 100% Presisi**: Preview struk sebelum cetak kini menggunakan renderer teks baris-per-baris (Courier, 32 kolom) yang identik dengan cetakan fisik printer thermal 58mm.

### 🔄 Sistem Auto-Update (Tanpa Uninstall)
- **In-App Auto Update**: Aplikasi secara otomatis mengecek versi terbaru ke server saat dibuka dan menampilkan dialog pembaruan.
- **Download APK Langsung**: Menambahkan endpoint `/download-apk` dengan MIME type yang benar agar file ter-download sebagai `.apk` di browser.

### ⏰ Penanganan Waktu (Multi-Timezone)
- **Presisi Jam Perangkat**: Memperbaiki masalah double-timezone offset sehingga waktu transaksi mengikuti jam lokal smartphone pengguna secara akurat (WIB / WITA / WIT).