<div align="center">

<img src="assets/icon/orbit-icon-1024.png" alt="ORBIT Icon" width="120" />

# ORBIT

<p>
  <img src="https://img.shields.io/badge/Bahasa_Indonesia-FF5A4E?style=for-the-badge" alt="Bahasa Indonesia" />
  <a href="README.en.md"><img src="https://img.shields.io/badge/English-2A2A2A?style=for-the-badge" alt="English" /></a>
</p>

Aplikasi alarm, stopwatch, dan timer Android berbasis Flutter dengan penjadwalan sistem yang presisi, dukungan audio kustom per alarm, serta kontrol bahasa dan tema.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.10+-0175C2?logo=dart&logoColor=white)
![Kotlin](https://img.shields.io/badge/Android-Kotlin-7F52FF?logo=kotlin&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

</div>

---

## Deskripsi Singkat

**ORBIT** dirancang sebagai aplikasi pengelola waktu harian yang ringan, cepat dibaca, dan tetap andal saat aplikasi ditutup maupun tanpa koneksi internet. Alarm dijadwalkan langsung melalui `AlarmManager` Android, sementara Stopwatch dan Timer tetap berjalan di latar belakang menggunakan penanda waktu perangkat.

## Tech Stack

- **Framework:** Flutter & Dart
- **Native Android:** Kotlin (`MethodChannel` & `EventChannel` untuk pemilih file audio, pemutaran stream alarm, kontrol lockscreen, dan sensor akselerometer)
- **Penjadwalan & Notifikasi:** `flutter_local_notifications`, `flutter_timezone`, `timezone`
- **Penyimpanan Lokal:** `shared_preferences`
- **Aset Vektor:** `flutter_svg` + custom 3D canvas painting

## Fitur Utama

- **Alarm Tepat Waktu & Offline:** Penjadwalan menggunakan `AlarmClock` mode agar alarm tetap berbunyi tepat waktu meski aplikasi ditutup, layar terkunci, atau perangkat tanpa sinyal internet, lengkap dengan penjadwalan ulang otomatis setelah restart.
- **Pengulangan & Tunda Fleksibel:** Pengaturan alarm sekali jalan atau berulang sesuai hari pilihan (`Sen`–`Min`), label alarm hingga 20 karakter, serta pilihan tunda `5`, `10`, atau `15` menit.
- **Suara Kustom Per Alarm:** Pilih nada bawaan atau buka file audio langsung dari penyimpanan perangkat, lengkap dengan preview suara sebelum disimpan.
- **Layar Alarm & Lockscreen:** Notifikasi prioritas penuh (*full-screen intent*) dengan tombol **Tunda** dan **Matikan** langsung dari notifikasi maupun layar penuh saat alarm berbunyi.
- **Stopwatch Persisten:** Hitung maju hingga presisi centisecond dengan pencatatan putaran (`Flag`), notifikasi pemicu, serta tetap berjalan saat berpindah menu atau aplikasi diminimalkan.
- **Timer dengan Shortcut & Notifikasi:** Hitung mundur dengan shortcut `1m`, `5m`, `10m`, stepper menit, suara peringatan, serta notifikasi push saat waktu habis.
- **Pengaturan Bahasa & Tampilan:** Dukungan penuh Bahasa Indonesia dan English, serta mode tampilan **Gelap**, **Terang**, dan **Sistem** yang tersimpan otomatis.

## Panduan Instalasi APK (Android)

Pilih file APK sesuai arsitektur perangkat Android yang digunakan:

| Varian APK | Arsitektur | Untuk Perangkat Apa |
|---|---|---|
| `ORBIT-arm64-v8a-release.apk` | **ARMv8 (64-bit)** | **Direkomendasikan** untuk hampir semua HP Android modern keluaran 2017 ke atas. |
| `ORBIT-armeabi-v7a-release.apk` | **ARMv7 (32-bit)** | Untuk HP Android lawas atau perangkat entry-level yang masih menggunakan sistem 32-bit. |
| `ORBIT-x86_64-release.apk` | **x86_64 (64-bit)** | Untuk emulator Android di PC/Laptop, tablet, atau Chromebook berbasis prosesor x86_64. |
| `ORBIT-universal-release.apk` | **Universal** | Berisi seluruh arsitektur; pilih ini jika ragu jenis prosesor HP yang digunakan. |

### Catatan Perizinan Android

Saat pertama kali dibuka, ORBIT akan meminta izin **Notifikasi**, **Alarm Tepat Waktu**, **Full-Screen Intent**, dan **Akses Audio** agar alarm, timer, dan pemilih file suara dapat bekerja penuh. Pada beberapa merek HP dengan pembatasan baterai ketat, izinkan ORBIT berjalan di latar belakang melalui pengaturan baterai perangkat.
