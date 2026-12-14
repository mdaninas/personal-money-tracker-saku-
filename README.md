# Saku

Catat pemasukan dan pengeluaran dalam rupiah, lihat ke mana uangmu pergi, dan bandingkan arus kas dari bulan ke bulan. Saku berjalan di Android tanpa akun dan tanpa koneksi internet.

**[Unduh APK Android v0.2.0](https://github.com/mdaninas/personal-money-tracker-saku-/releases/download/v0.2.0/Saku-0.2.0.apk)** · [Catatan rilis dan SHA-256](https://github.com/mdaninas/personal-money-tracker-saku-/releases/tag/v0.2.0) · [Panduan pengembang](#panduan-pengembang)

Kode di cabang `main` sudah mendukung [empat bahasa](#mengganti-bahasa) untuk v0.3.0. APK v0.2.0 di atas masih menggunakan bahasa Indonesia saja.

<p align="center">
  <img src="docs/screenshots/beranda.png" width="30%" alt="Beranda dengan saldo dan grafik arus kas enam bulan">
  <img src="docs/screenshots/tambah.png" width="30%" alt="Formulir transaksi berisi nominal, kategori, tanggal, dan catatan">
  <img src="docs/screenshots/kategori.png" width="30%" alt="Diagram pengeluaran per kategori dan persentasenya">
</p>

*Semua gambar menggunakan data contoh. Saat pertama kali dibuka, Saku menampilkan saldo nol dan riwayat kosong.*

## Instalasi

Unduh berkas `Saku-0.2.0.apk` dari [GitHub Releases](https://github.com/mdaninas/personal-money-tracker-saku-/releases) dan buka di perangkat dengan Android 7.0 atau lebih baru. APK mendukung `arm64-v8a`, `armeabi-v7a`, dan `x86_64`.

Jika versi 0.1.0 dari proyek ini sudah terpasang dengan tanda tangan yang sama, pilih **Perbarui**. **Jangan hapus aplikasi lama untuk memperbarui versi.** Menghapus aplikasi atau data aplikasi dapat menghilangkan seluruh riwayat.

APK ini ditujukan untuk uji pribadi. Paket dibuat dalam mode rilis dengan kunci debug lokal. Pengujian otomatis sudah dijalankan di komputer, tetapi pemasangan dan penggunaan di perangkat Android belum diuji.

## Mengganti bahasa

Di **Beranda** atau **Riwayat**, ketuk ikon bahasa di sebelah kanan kalender. Pilih **Bahasa Indonesia** (bawaan), **English**, **日本語** (Jepang), atau **简体中文** (Mandarin dengan aksara sederhana). Saku langsung mengganti bahasa dan menyimpan pilihan di perangkat.

Kategori, grafik, kalender, dan pemisah ribuan mengikuti bahasa yang dipilih. Misalnya, Rp42.000 tampil sebagai Rp42,000 dalam [tampilan bahasa Inggris](docs/screenshots/english.png). Nilai transaksi tetap dalam rupiah. Catatan yang kamu tulis dan periode yang sedang dibuka tetap sama.

## Mencatat transaksi

1. Ketuk **+** dan pilih **Pemasukan** atau **Pengeluaran**.
2. Masukkan nominal, pilih kategori dan tanggal, lalu tambahkan catatan bila perlu. Ketuk **Simpan transaksi**.
3. Buka **Riwayat** untuk mencari catatan atau kategori dan menyaring jenis transaksi. Ketuk transaksi untuk mengubah atau menghapusnya.

Ikon mata di kartu saldo menyamarkan nominal pada beranda, grafik, dan riwayat. Nominal tetap terlihat saat formulir ubah dibuka.

## Melihat keuangan per periode

Ketuk kalender di kanan atas **Beranda** atau **Riwayat**. Pilih **Rentang tanggal**, tentukan tanggal mulai dan akhir, lalu ketuk **Terapkan**. Kedua tanggal ikut dihitung. Pilih tanggal yang sama untuk melihat satu hari, atau gunakan pintasan **Hari ini**, **7 hari terakhir**, dan **30 hari terakhir**.

<p align="center">
  <img src="docs/screenshots/pilih-periode.png" width="30%" alt="Pilihan tanggal mulai dan akhir dengan tiga pintasan">
  <img src="docs/screenshots/periode.png" width="30%" alt="Selisih pemasukan dan pengeluaran selama periode 30 hari">
  <img src="docs/screenshots/riwayat.png" width="30%" alt="Riwayat transaksi dengan pencarian dan filter">
</p>

| Tampilan | Angka utama | Grafik arus kas |
| --- | --- | --- |
| Bulanan | **Saldo total** dari seluruh transaksi. Pemasukan dan pengeluaran di bawahnya mengikuti bulan pilihan. | Enam bulan hingga bulan pilihan |
| Rentang tanggal | **Selisih periode** dari pemasukan dikurangi pengeluaran selama rentang pilihan | Harian untuk 1–7 hari, mingguan untuk 8–42 hari, lalu per bulan atau gabungan beberapa bulan |

Ketuk batang grafik untuk melihat nominal persisnya. Pilih **Kategori** dari menu grafik untuk melihat porsi tiap kategori pengeluaran. Periode tetap aktif saat berpindah tampilan atau mengubah transaksi. Untuk kembali ke bulan berjalan, pilih **Bulanan** lalu **Bulan ini**.

## Penyimpanan data

Rust menyimpan transaksi di `ledger.json` dalam direktori privat Android `noBackupFilesDir`. Nominal disimpan sebagai bilangan bulat dari Rp1 hingga Rp999.999.999.999 per transaksi. Setiap perubahan ditulis ke berkas sementara sebelum menggantikan berkas lama.

Saku belum memiliki pencadangan, sinkronisasi, atau enkripsi tambahan di tingkat aplikasi.

## Panduan pengembang

Antarmuka menggunakan Flutter. Rust menangani validasi transaksi, penyimpanan, saldo, dan pengelompokan data grafik. Dart memanggil Rust lewat FFI di isolate terpisah. Kotlin memberikan lokasi penyimpanan privat Android dan menyimpan pilihan bahasa di `SharedPreferences`, terpisah dari berkas transaksi.

### Menyiapkan proyek

Lingkungan pengembangan mencakup Flutter 3.47.0, Dart 3.13, Rust stable dengan rustup, Android SDK 36, dan NDK 28.2.13676358. Pastikan `flutter doctor` mengenali Android SDK dan JDK.

```sh
git clone https://github.com/mdaninas/personal-money-tracker-saku-.git
cd personal-money-tracker-saku-
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
flutter pub get
flutter gen-l10n
```

Jalankan `flutter run` dengan perangkat Android terhubung, atau gunakan perintah berikut untuk membuat APK. Gradle memanggil Cargo untuk ketiga arsitektur Android.

```sh
flutter build apk --release
```

Hasilnya ada di `build/app/outputs/flutter-apk/app-release.apk`. Untuk distribusi produksi, atur kunci rilis sendiri di [konfigurasi Gradle](android/app/build.gradle.kts). Jangan masukkan berkas kunci atau kata sandi ke repositori.

### Pengujian

Buat pustaka Rust untuk komputer pengembangan sebelum menjalankan tes Flutter. Tes yang memerlukan pustaka ini akan dilewati jika berkasnya belum tersedia.

```sh
cargo test --locked --manifest-path native/Cargo.toml
cargo build --locked --manifest-path native/Cargo.toml
flutter analyze lib test
flutter test --dart-define=SAKU_PREVIEW=true
```

Opsi `SAKU_PREVIEW` mengaktifkan pengujian tampilan yang menulis PNG ke `dist/` menggunakan data sementara. Jalankan `flutter test` tanpa opsi tersebut untuk melewati pembuatan gambar.

<details>
<summary>Memakai Rust lokal di Windows</summary>

Jika Rust terpasang di `.tools` dalam folder proyek, jalankan blok berikut di PowerShell sebelum menjalankan Cargo. Pengaturan ini hanya berlaku pada sesi tersebut.

```powershell
$local = (Resolve-Path .tools).Path
$env:CARGO_HOME = "$local\cargo"
$env:RUSTUP_HOME = "$local\rustup"
$env:Path = "$env:CARGO_HOME\bin;$env:Path"
```

</details>

### Struktur kode

| Lokasi | Fungsi |
| --- | --- |
| [lib/](lib/) | Tampilan, formulir, filter, grafik, dan penghubung FFI |
| [lib/l10n/](lib/l10n/) | Terjemahan dalam berkas ARB. Jalankan `flutter gen-l10n` setelah mengubah teks. |
| [native/src/ledger.rs](native/src/ledger.rs) | Validasi, perubahan transaksi, dan perhitungan saldo |
| [native/src/period.rs](native/src/period.rs) | Rentang tanggal dan pengelompokan grafik |
| [native/src/storage.rs](native/src/storage.rs) | Pembacaan dan penyimpanan berkas transaksi |
| [android/](android/) | Integrasi Android serta kompilasi pustaka Rust |
| [test/](test/) | Pengujian antarmuka dan pembuatan pratinjau |

### Font dan ikon

[Plus Jakarta Sans](https://github.com/google/fonts/tree/main/ofl/plusjakartasans) disertakan bersama [lisensi OFL](assets/fonts/OFL.txt). Ikon menggunakan [Lucide](https://pub.dev/packages/lucide_icons_flutter) dan Material Icons.
