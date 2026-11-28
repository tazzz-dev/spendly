# Signing Android Spendly

Panduan ini menjelaskan cara menandatangani APK release agar bisa dipasang
**menimpa** aplikasi yang sudah ada di HP tanpa menghapus data transaksi.

## Kenapa harus kunci yang sama?

Android menolak update jika sidik tanda tangan APK berbeda dari yang terpasang
(`INSTALL_FAILED_UPDATE_INCOMPATIBLE`). Satu-satunya jalan keluar adalah
uninstall, dan itu berarti **semua data lokal hilang**.

APK Spendly yang beredar ditandatangani dengan satu keystore tetap. Keystore
itu **wajib** disimpan dan dipakai di semua laptop yang melakukan build.

> Jangan pernah membuat keystore baru untuk aplikasi ini. Jangan juga
> meng-commit keystore, `key.properties`, atau file `.env` berisi password.

## File yang tidak boleh di-commit

Sudah otomatis diabaikan oleh `.gitignore`:

- `android/key.properties`
- `*.jks`, `*.keystore`
- `.env`, `.env.*`

## Cara menyiapkan kredensial

### Opsi A - `android/key.properties`

Buat file `android/key.properties`:

```properties
storeFile=C:/Users/<nama>/.spendly/spendly-signing/spendly-release.keystore
storePassword=<store-password>
keyAlias=androiddebugkey
keyPassword=<key-password>
```

Path relatif di-resolve dari folder `android/`. Path absolut juga boleh.

### Opsi B - variabel lingkungan

```powershell
$env:SPENDLY_KEYSTORE_FILE = "C:\Users\<nama>\.spendly\spendly-signing\spendly-release.keystore"
$env:SPENDLY_KEYSTORE_PASSWORD = "<store-password>"
$env:SPENDLY_KEY_ALIAS = "androiddebugkey"
$env:SPENDLY_KEY_PASSWORD = "<key-password>"
```

Atau muat dari file env:

```powershell
./tools/load-signing-env.ps1 -Path "$HOME\.spendly\spendly-signing\spendly-signing.env"
```

`key.properties` diprioritaskan di atas variabel lingkungan.

## Build dan pasang

1. Naikkan versi di `pubspec.yaml`. Android menolak APK dengan `versionCode`
   yang sama atau lebih kecil.

   ```yaml
   version: 1.0.1+2   # name+build; +2 wajib lebih besar dari build sebelumnya
   ```

2. Build:

   ```powershell
   flutter build apk --release
   ```

3. Pasang tanpa menghapus data:

   ```powershell
   adb install -r build\app\outputs\flutter-apk\app-release.apk
   ```

## Verifikasi tanda tangan

Cek sertifikat APK hasil build:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\<versi>\apksigner.bat" verify --print-certs `
  build\app\outputs\flutter-apk\app-release.apk
```

Bandingkan `SHA-256` dengan nilai yang tercatat di paket signing. Kalau berbeda,
jangan dipasang - kemungkinan keystore yang dipakai salah.

## Kalau keystore tidak tersedia

Build tetap berhasil: `android/app/build.gradle.kts` otomatis jatuh ke debug
signing. APK itu **hanya untuk uji coba** dan tidak bisa dipasang menimpa versi
release di HP pengguna.

## Kehilangan keystore

Tidak ada mekanisme pemulihan. Update berhenti; pengguna harus uninstall (data
hilang) lalu install ulang. Simpan cadangan keystore di minimal dua tempat aman
dan terpisah.
