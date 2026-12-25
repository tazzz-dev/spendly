# Aturan repo

## Alur perubahan

- Setiap perubahan dimulai dari branch baru yang dibuat dari `main`. Jangan commit langsung ke `main`.
- Merge ke `main` hanya lewat Pull Request (PR).
- Branch dihapus setelah PR di-merge.

## Penamaan commit dan branch

Format commit: `TIPE: pesan` (contoh: `FEAT: tambah filter tanggal`).

Format branch: `tipe/slug-kebab` (contoh: `feat/tambah-filter-tanggal`).

| Jenis pekerjaan | Tipe commit | Contoh commit | Contoh branch |
| --- | --- | --- | --- |
| Fitur atau tambahan baru | `FEAT` | `FEAT: tambah filter tanggal` | `feat/tambah-filter-tanggal` |
| Perbaikan bug | `BUG` | `BUG: perbaiki saldo saat muat gagal` | `bug/perbaiki-saldo-muat-gagal` |
| Hapus modul yang tidak terpakai | `REFACTOR` | `REFACTOR: hapus modul Scan AI` | `refactor/hapus-modul-scan-ai` |

Tipe lain dengan format yang sama boleh dipakai bila perlu, misalnya `DOCS:`, `CHORE:`, `BUILD:`, atau `PERF:`; branch-nya memakai huruf kecil dari tipe tersebut (`docs/`, `chore/`, `build/`, `perf/`).

## Spendly — PRD (source of truth)

- Project: Spendly (`spendly`)
- PRD: `D:/PROJECT/001-ObsidianVault/Spendly/PRD.md`
- Glossary: `D:/PROJECT/001-ObsidianVault/Spendly/GLOSSARY.md`
- ADR: `D:/PROJECT/001-ObsidianVault/Spendly/ADRs/`
- Read the PRD before planning, coding, or reviewing. Requirements come from it.
- If a change contradicts the PRD, update the PRD first, then the code.

## Aturan proyek

- Aturan emulator, data AVD, dan verifikasi perangkat ada di `.omp/RULES.md` dan tetap berlaku.
