# Aturan Proyek

## Emulator: selalu Samsung A14 5G

Saat diminta menjalankan emulator, menjalankan aplikasi di emulator, atau
menguji UI Android, gunakan AVD **`Samsung_A14_5G`**. Jangan memakai
`Medium_Phone` dan jangan membuat AVD baru.

- AVD: `Samsung_A14_5G` — Android 14 (API 34), x86_64, Play Store, snapshot
  `default_boot`.
- Emulator: `%LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe`
- ADB: `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`
- Data AVD di host: `~/.android/avd/Samsung_A14_5G.avd/` (jangan dihapus).

```bash
"$LOCALAPPDATA/Android/Sdk/emulator/emulator.exe" -avd Samsung_A14_5G
# tanpa jendela untuk sesi agen:
"$LOCALAPPDATA/Android/Sdk/emulator/emulator.exe" -avd Samsung_A14_5G \
  -no-window -no-audio -no-boot-anim
```

Tunggu `adb shell getprop sys.boot_completed` bernilai `1` sebelum melapor
emulator siap.

## Data bawaan tidak boleh hilang

AVD ini berisi data kerja milik pengguna:

- Paket `com.pencatatankeuangan.pencatatan_keuangan` sudah terpasang.
- Basis data `app_flutter/pencatatan_keuangan.sqlite` (drift, skema v4).
- Baseline terverifikasi 2026-12-08: 9 rekening (BLU, BNI, BSI, Dana, Gopay,
  OVO, ShopeePay, Uang Tunai (Dompet), Uang Tunai (Simpan)), 743 transaksi
  (2025-09-14 s/d 2026-10-21), 1 anggaran, 2 kategori anggaran.

Dilarang, karena menghapus data:

- `emulator -wipe-data`, `adb uninstall`, `adb shell pm clear`, atau membuat
  AVD baru sebagai pengganti.
- Memasang APK/release dengan keystore berbeda dari yang terpasang.

Pasang pembaruan tanpa menghapus data: `flutter run -d emulator-5554` (debug,
keystore debug yang sama) atau `adb install -r <apk>` bertanda tangan sama.
Sebelum instalasi yang berisiko, salin dulu DB:

```bash
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
PKG=com.pencatatankeuangan.pencatatan_keuangan
mkdir -p .local/a14-backup
for f in pencatatan_keuangan.sqlite pencatatan_keuangan.sqlite-wal \
         pencatatan_keuangan.sqlite-shm; do
  "$ADB" exec-out run-as "$PKG" cat "app_flutter/$f" \
    > ".local/a14-backup/$f"
done
```

## Verifikasi wajib setelah emulator siap

```bash
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
PKG=com.pencatatankeuangan.pencatatan_keuangan
"$ADB" shell pm list packages | grep -q "$PKG" || echo "PAKET HILANG"
"$ADB" shell run-as "$PKG" ls -l app_flutter/pencatatan_keuangan.sqlite
```

Tarik DB (`adb exec-out run-as ... cat`) lalu hitung dengan sqlite3/Python:
harus ada 9 rekening dan **minimal** 743 transaksi. Jumlah boleh bertambah,
tidak boleh berkurang. Jika paket atau data hilang, jangan `-wipe-data`;
pulihkan `.local/a14-backup/` lebih dulu.
