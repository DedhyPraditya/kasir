# Panduan Rilis & UI `mobile-pos`

## Aturan Rilis & Info Pembaruan
- Setiap kali melakukan pembaruan aplikasi, perbarui nomor versi di `pubspec.yaml` dan tambahkan entri versi terbaru di urutan paling atas pada `_changelog` (`lib/about_page.dart`) serta `CHANGELOG.md`.
- Tulis seluruh poin pembaruan di `lib/about_page.dart` dan `CHANGELOG.md` menggunakan bahasa marketing yang ramah pengguna (fokus pada manfaat bagi kasir dan toko), bukan bahasa teknis.
- Pertahankan mekanisme penanda merah otomatis (`kLatestChangelogVersion => _changelog.first.version` bersama `OfflineStore.hasUnreadChangelog`): tanda merah di tab `Setting` (`lib/floating_nav_bar.dart`) dan kartu `Tentang Aplikasi` (`lib/settings_page.dart`) wajib muncul kembali setiap ada pembaruan versi baru dan otomatis hilang setelah pengguna membuka halaman `Tentang Aplikasi` (`lib/about_page.dart`).

## Aturan UI `mobile-pos`
- Jangan tambahkan kembali tombol Info `(i)` di AppBar `PosHomePage` (`lib/pos_page.dart`); arahkan pengguna ke halaman Info melalui menu `Setting`.
- Judul AppBar `PosHomePage` cukup menampilkan `"deo'ku"` tanpa subjudul nama kasir.
- Status printer Bluetooth di `ReconciliationPage` (`lib/reconciliation_page.dart`) bersifat non-blocking: jika tidak ada printer Bluetooth yang terhubung, proses simpan Tutup Kas tetap harus bisa dilanjutkan.
