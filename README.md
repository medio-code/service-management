# Servis Kendaraan

Aplikasi Android (Flutter + SQLite/Drift) untuk mencatat servis, BBM, dan pengingat kendaraan. Data tersimpan lokal; backup berupa ZIP (data + foto struk).

## Menjalankan

```bash
flutter pub get
dart run build_runner build   # menghasilkan app_database.g.dart
flutter test
flutter run                   # butuh Android SDK + perangkat/emulator
```

## Build APK di GitHub

Push ke branch `main`. Workflow `.github/workflows/build-apk.yml` menjalankan analyze, test, dan `flutter build apk --release`. APK ada di Artifacts pada run tersebut.

## Fitur

- Garasi: banyak kendaraan, satu aktif.
- Catat servis (foto struk, tautan ke pengingat), catat BBM (hitung km/L full-to-full).
- Pengingat berulang (mis. oli tiap 5.000 km / 6 bulan) atau sekali pakai (mis. STNK 12 Mar 2027).
- Dashboard dengan grafik pengeluaran 6 bulan.
- Backup / restore ZIP.

## Login Google & sinkronisasi Drive

Login bersifat opsional. Setelah masuk, data (ZIP: data + foto struk) disinkronkan
ke folder tersembunyi `appDataFolder` di Google Drive akun tersebut (scope `drive.appdata`).
Sinkronisasi menimpa berkas backup lama; pemulihan mengganti seluruh data lokal.

Konfigurasi sekali saja:
1. Google Cloud Console: aktifkan **Google Drive API**, buat OAuth consent screen.
2. Buat OAuth client **Android** (package `id.co.steradian.service_management` + SHA-1 keystore rilis)
   dan OAuth client **Web application**.
3. GitHub repo → Settings → Secrets and variables → Actions:
   - Variable `GOOGLE_SERVER_CLIENT_ID` = Client ID tipe Web
   - Secrets `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS` (keystore tetap agar SHA-1 tidak berubah)
