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
