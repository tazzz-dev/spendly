# Spendly — swipe hari, judul anggaran, halaman riwayat, tombol edit

## Context

Permintaan (literal):
1. Tab Transaksi: pindah hari bisa dengan slide/geser, bukan hanya tombol `<` `>`.
2. Mengetuk kartu anggaran membuka riwayat transaksi kategori anggaran itu dalam bentuk kartu-kartu per periode (minggu/bulan); menekan kartu periode membuka daftar transaksi periode tersebut.
3. Anggaran punya judul; form edit menampilkan judul, kategori terpilih, nominal, periode.
4. Edit anggaran lewat tombol bertulisan **Edit** (tanpa ikon) di bagian bawah halaman riwayat, bukan ketukan di kartu.
5. Saran judul/kategori harus mencari **seluruh** riwayat nilai, bukan hanya beberapa teratas: pernah menulis `Gojek`, lalu mengetik `goj` → chip `Gojek` muncul.

End state: kartu anggaran hanya membuka halaman riwayat; halaman itu menampilkan judul, kategori, ringkasan periode berjalan, dan **kartu per periode** (mingguan/bulanan) berisi label rentang, jumlah transaksi, dan total periode — tanpa baris transaksi. Menekan kartu membuka layar daftar transaksi periode itu. Edit anggaran lewat tombol penuh bertulisan **Edit** tanpa ikon di bagian bawah halaman riwayat. Judul tersimpan di SQLite (skema v5) dan ikut sinkronisasi. Saran judul/kategori mencari seluruh nilai tersimpan, sehingga ketikan parsial seperti `goj` menemukan `Gojek` walau sudah banyak saran lain.

Temuan penting: working tree saat ini **sudah** merutekan `BudgetProgressCard.onTap` ke `BudgetDetailScreen` (`lib/features/budgets/budget_screen.dart:_openDetail`). Jadi pekerjaan riwayat adalah mempertahankan rute itu, menambah judul, mengganti daftar satu periode menjadi kartu per periode, memindahkan tombol edit, dan membuktikannya lewat test — bukan membuat layar baru dari nol.

Eksekusi per tab: Task 1 (transaksi) tidak berbagi file. Task 2 (judul), Task 3 (query riwayat per periode), dan Task 4 (UI detail + tombol Edit) berbagi `budget.dart`/`budget_repository.dart`/`providers.dart`, jadi dijalankan berurutan di tab masing-masing: Task 2 selesai dan ter-commit, baru Task 3, lalu Task 4. Task 5 (saran) menyentuh `providers.dart` yang juga disentuh Task 3, jadi dijalankan setelah Task 3 (boleh setelah Task 4). Tiap task punya batas commit sendiri.

## Approach

### Task 1 — Swipe hari di tab Transaksi

File: `lib/features/transactions/transaction_list_screen.dart`.

Di `_TransactionListScreenState.build`, bungkus **isi** `Expanded` (bukan header dan bukan `_WalletFilterBar`) dengan gesture horizontal:

```dart
Expanded(
  child: GestureDetector(
    key: const Key('day_swipe_area'),
    behavior: HitTestBehavior.opaque,
    onHorizontalDragEnd: (details) {
      final velocity = details.primaryVelocity ?? 0;
      if (velocity > 200) {
        _shiftDay(-1); // geser ke kanan = hari sebelumnya
      } else if (velocity < -200) {
        _shiftDay(1); // geser ke kiri = hari berikutnya
      }
    },
    child: entries.when(...), // isi yang sekarang ada di Expanded
  ),
)
```

- Ambang 200 px/s agar scroll vertikal tidak memicu pindah hari; `GestureDetector` horizontal kalah dari recognizer vertikal `ListView`.
- Jangan bungkus `Column`/`_WalletFilterBar`: filter dompet adalah `ListView` horizontal dan harus tetap bisa digeser tanpa mengganti hari.
- Tombol `day_previous`/`day_next` dan date picker tetap ada; perilakunya tidak berubah.

Test: `test/features/transactions/transaction_list_screen_test.dart`.
- Tambah test setelah test tombol kurung: `await tester.fling(find.byKey(const Key('day_swipe_area')), const Offset(-300, 0), 1000); await tester.pumpAndSettle();` → header menjadi `AppDate.weekdayReadable(AppDate.shift(today, 1))`.
- Fling `Offset(300, 0)` → kembali ke hari ini.
- Pertahankan test tombol yang sudah ada.

### Persiapan dokumen (sebelum Task 2)

`AGENTS.md` mewajibkan PRD diperbarui lebih dulu bila perubahan menyimpang. Lakukan edit ini **sebelum** Task 2 menyentuh kode:

- `D:/PROJECT/001-ObsidianVault/Spendly/PRD.md`:
  - User Story 16: tambah "berjudul" (anggaran punya judul).
  - Implementation Decisions **Anggaran**: tambah kalimat "Setiap anggaran punya judul wajib; kartu menampilkan judul sebagai baris utama dan kategori sebagai baris kedua. Detail dibuka dari kartu dan memuat kartu-kartu riwayat per periode (minggu atau bulan) berisi label rentang, jumlah, dan total, terbaru di atas; menekan kartu periode membuka daftar transaksinya. Tombol edit bertulisan 'Edit' berada di bawah halaman detail."
  - Ganti "Skema basis data saat ini versi 4" → "versi 5".
  - Ganti "Model data (ERD). Skema SQLite v4" → "v5".
- `docs/SPEC.md` §5.7:
  - A-5: kartu menampilkan **judul** + daftar kategori, bukan hanya kategori.
  - A-7: form memuat **Judul wajib**, kategori, nominal, periode.
  - A-9: detail menampilkan ringkasan periode berjalan dan kartu riwayat per periode (minggu/bulan) berisi label rentang, jumlah, dan total, terbaru di atas; menekan kartu membuka daftar transaksi periode itu. Tombol ubah bertulisan **Edit** di bagian bawah detail; hapus tetap di form.
- `docs/DATA-MODEL.md`: tambah baris `title` di tabel `budgets`; tambah `### Migrasi v4 → v5` dengan SQL yang sama seperti 2a; ubah "Versi saat ini: 4" → 5 dan daftar menjadi "v5 judul anggaran".
- `D:/PROJECT/001-ObsidianVault/Spendly/erd.json`: tambah atribut budgets `{ "name": "title", "type": "TEXT" }` setelah `id`. Lalu regenerasi diagram:

```powershell
node C:\Users\TAAZZZ\.agents\skills\archify\bin\archify.mjs finalize erd D:/PROJECT/001-ObsidianVault/Spendly/erd.json D:/PROJECT/001-ObsidianVault/Spendly/erd.html --browser-check --no-update-notice
node C:\Users\TAAZZZ\.agents\skills\archify\bin\archify.mjs export-svg erd D:/PROJECT/001-ObsidianVault/Spendly/erd.json D:/PROJECT/001-ObsidianVault/Spendly/erd.svg --theme dark
```

### Task 2 — Judul anggaran (skema v5)

**2a. Tabel & migrasi**

- `lib/data/db/tables.dart`, `class Budgets`: tambah sebelum `category`:

```dart
/// Judul bebas yang ditampilkan di kartu dan halaman riwayat.
TextColumn get title => text()();
```

- `lib/data/db/app_database.dart`:
  - `currentSchemaVersion = 5`; tambah riwayat komentar `- 5: judul anggaran (budgets.title)`.
  - Di `onUpgrade`, setelah blok `if (from < 4)`:

```dart
// v4 → v5: judul anggaran. Baris lama memakai ringkasan kategori lama
// supaya tidak ada anggaran tanpa judul.
if (from < 5) {
  await customStatement(
    "ALTER TABLE budgets ADD COLUMN title TEXT NOT NULL DEFAULT ''",
  );
  await customStatement(
    "UPDATE budgets SET title = category WHERE TRIM(title) = ''",
  );
  await customStatement(
    'INSERT OR IGNORE INTO schema_migrations (version, applied_at) '
    'VALUES (?, ?)',
    [5, DateTime.now().millisecondsSinceEpoch],
  );
}
```

- Regenerasi drift: `dart run build_runner build --delete-conflicting-outputs`. Ini memperbarui `lib/data/db/app_database.g.dart`; jangan edit file generated manual.

**2b. Domain & repository**

- `lib/domain/budget.dart`, `class CategoryBudget`:
  - Tambah `required this.title,` dan `final String title;` (sebelum `categories`).
  - Tambah:

```dart
/// Judul untuk UI; jatuh ke daftar kategori bila data lama kosong.
String get displayTitle {
  final value = title.trim();
  return value.isEmpty ? label : value;
}
```

  - `label` tetap `categories.join(' + ')` (dipakai sebagai subjudul dan test lama).

- `lib/data/budget_repository.dart`:
  - `save` menjadi:

```dart
Future<String> save({
  String? id,
  required String title,
  required List<String> categories,
  required BudgetPeriod period,
  required int amount,
  int warnPercent = 80,
}) async { ... }
```

  - `final cleanTitle = title.trim();` → `throw ArgumentError.value(title, 'title', 'Judul wajib diisi.')` bila kosong.
  - `BudgetsCompanion(... title: Value(cleanTitle) ...)` untuk update dan `BudgetsCompanion.insert(... title: cleanTitle ...)` untuk insert. `category: names.join(', ')` tetap ditulis sebagai ringkasan kompatibilitas/sinkronisasi.
  - `watchProgress`: tambah `b.title AS title` di SELECT dan `title: row.read<String>('title')` saat membentuk `CategoryBudget`.
  - `watchExpenses` belum diubah di task ini; query riwayat per periode menggantikannya di Task 3.

**2c. Form**

`lib/features/budgets/budget_form_screen.dart`:
- State: `late final TextEditingController _title;`
- `initState`: `_title = TextEditingController(text: widget.budget?.title ?? '');`
- `dispose`: `_title.dispose();`
- Di `ListView`, sebelum `budget_category_box`, tambah:

```dart
TextFormField(
  key: const Key('budget_title'),
  controller: _title,
  textCapitalization: TextCapitalization.sentences,
  textInputAction: TextInputAction.next,
  decoration: const InputDecoration(
    labelText: 'Judul',
    hintText: 'Contoh: Belanja mingguan',
    border: OutlineInputBorder(),
  ),
  validator: (value) =>
      (value ?? '').trim().isEmpty ? 'Judul wajib diisi.' : null,
),
const SizedBox(height: 20),
```

- `_save`: setelah validasi form, `final title = _title.text.trim();` dan kirim `title: title` ke `repository.save`. Urutan field form: Judul → Kategori → Batas pengeluaran → Periode.
- Form tetap memuat tombol hapus di AppBar untuk mode edit.

**2d. Tampilan kartu**

`lib/features/budgets/budget_progress_card.dart`: baris utama memakai `budget.displayTitle` (bukan `budget.label`), lalu baris kecil kategori:

```dart
Text(budget.displayTitle, style: theme.textTheme.titleMedium),
const SizedBox(height: 2),
Text(budget.label, style: theme.textTheme.bodySmall),
```

AppBar halaman detail tidak disentuh di task ini; perubahan itu milik Task 4 supaya file sumber tiap task terpisah.

**2e. Test yang ikut berubah**

- `test/features/budgets/budget_screen_test.dart`: setiap `CategoryBudget(...)` tambah `title: ...`; test kartu memastikan judul tampil (mis. `find.text('Belanja Mingguan')`). Test form simpan: `expect(rows.single.title, 'Belanja mingguan')`; tambah test `budget_title` kosong → `find.text('Judul wajib diisi.')` dan tidak ada baris baru.
- `test/domain/budget_test.dart`: konstruksi `CategoryBudget` tambah `title`; tambah test `displayTitle` jatuh ke `label` saat title kosong.
- `test/data/budget_repository_test.dart`: semua `budgets.save(...)` (12 panggilan) tambah `title: ...`; test ubah anggaran pastikan `rows.single.budget.title` berubah; test simpan judul kosong → `throwsArgumentError`.
- Semua pemanggil `CategoryBudget(` yang tersisa: `grep -rn "CategoryBudget(" lib test` harus hanya menunjuk konstruksi yang sudah diberi `title`.

**2f. Sinkronisasi & Supabase**

- `lib/data/sync/sync_tables.dart`, `SyncTable('budgets')`: tambah `'title'` setelah `'id'`.
- `supabase/schema.sql`, `public.budgets`: tambah `title text not null default '',` di `create table`; setelah blok create tambah:

```sql
alter table public.budgets
  add column if not exists title text not null default '';
```

- Jika project Supabase benar-benar dipakai, jalankan `ALTER TABLE` di SQL editor sebelum sinkronisasi pertama; tanpa itu upsert `title` akan gagal. Tidak ada akses project dari repo, jadi langkah ini manual dan di luar test.

### Task 3 — Query riwayat semua periode + pengelompokan

File: `lib/domain/budget.dart`, `lib/data/budget_repository.dart`, `lib/data/providers.dart`, test data/domain.

Daftar berubah dari satu periode menjadi seluruh transaksi kategori anggaran, lalu dikelompokkan per periode anggaran (mingguan → minggu, bulanan → bulan). Ringkasan `BudgetProgressCard` di atas tetap memakai periode berjalan dari `budgetProgressProvider`.

**3a. Domain**

- **Jangan hapus** `BudgetExpenseQuery` di task ini; detail masih memakainya sampai Task 4.
- Tambah setelah `BudgetLine`:

```dart
/// Transaksi satu periode anggaran, untuk kartu riwayat per periode.
class BudgetPeriodGroup {
  const BudgetPeriodGroup({required this.range, required this.lines});

  final BudgetRange range;
  final List<BudgetLine> lines;

  int get total => lines.fold(0, (sum, line) => sum + line.amount);
}

/// Kelompokkan transaksi per periode [period] lalu urutkan periode terbaru
/// di atas. Periode tanpa transaksi tidak menghasilkan grup.
List<BudgetPeriodGroup> groupBudgetLinesByPeriod(
  Iterable<BudgetLine> lines,
  BudgetPeriod period,
) {
  final grouped = <String, List<BudgetLine>>{};
  final ranges = <String, BudgetRange>{};
  for (final line in lines) {
    final range = period.rangeFor(line.date);
    ranges[range.start] = range;
    grouped.putIfAbsent(range.start, () => []).add(line);
  }
  final keys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final key in keys)
      BudgetPeriodGroup(
        range: ranges[key]!,
        lines: grouped[key]!
          ..sort((a, b) {
            final byDate = b.date.compareTo(a.date);
            if (byDate != 0) return byDate;
            return (b.time ?? '').compareTo(a.time ?? '');
          }),
      ),
  ];
}
```

**3b. Repository**

- Tambah method baru tanpa menghapus `watchExpenses` (dihapus di Task 4):

```dart
/// Seluruh pengeluaran yang masuk hitungan [budgetId], lintas periode.
///
/// Aturan baris sama dengan `watchProgress`: hanya `expense`, bukan baris
/// cermin hutang, kategori dicocokkan tanpa membedakan huruf besar/kecil dan
/// spasi tepi. Pengelompokan periode dilakukan pemanggil.
Stream<List<BudgetLine>> watchExpenseHistory(String budgetId) { ... }
```

SQL: salinan query `watchExpenses` tanpa `AND t.date BETWEEN ? AND ?`; variabel hanya `budgetId`. Tetap `ORDER BY t.date DESC, COALESCE(NULLIF(t.time, ''), '') DESC, t.created_at DESC`.

**3c. Provider**

- Tambah provider baru tanpa menghapus `budgetExpensesProvider` (dihapus di Task 4):

```dart
/// Riwayat pengeluaran sebuah anggaran, lintas periode.
final budgetExpenseHistoryProvider = StreamProvider.autoDispose
    .family<List<BudgetLine>, String>(
      (ref, budgetId) =>
          ref.watch(budgetRepositoryProvider).watchExpenseHistory(budgetId),
    );
```

**3d. Test**

- `test/data/budget_repository_test.dart`: **tambah** test baru untuk `watchExpenseHistory(id)` (test `watchExpenses` lama tetap sampai Task 4). Pakai setup yang sama dengan test "rincian anggaran memuat pengeluaran kategori pada periode"; test itu sudah menyiapkan transaksi `2026-11-29` kategori `Makan` sebagai "minggu lalu". Hasil `watchExpenseHistory`: 3 baris, kategori `['Transportasi', 'makan ', 'Makan']` pada urutan tanggal `['2026-12-04', '2026-12-01', '2026-11-29']`, total `100000`. Transaksi kategori lain, pemasukan, dan baris terhapus tetap tidak ikut. `budgetProgress spent` tetap `50000` (periode berjalan).
- `test/domain/budget_test.dart`: tambah test `groupBudgetLinesByPeriod` dengan dua transaksi minggu berbeda → dua grup, urutan terbaru dulu, `range.label` benar (`'30 Nov – 6 Des 2026'` lalu `'23–29 Nov 2026'`), `total` tiap grup benar; untuk bulanan, dua tanggal di bulan sama → satu grup.
- Verifikasi rute: `lib/features/budgets/budget_screen.dart` tidak berubah; `_openDetail` tetap `Navigator.push(BudgetDetailScreen(...))`. Di `budget_screen_test.dart` test "kartu anggaran membuka layar detail", ganti `'Detail Anggaran'` menjadi judul anggaran test dan tambah `expect(find.text('Ubah Anggaran'), findsNothing);`.

### Task 4 — Detail: kartu per periode (tap → daftar) + tombol Edit

File: `lib/features/budgets/budget_detail_screen.dart`, `lib/features/budgets/budget_period_screen.dart` (baru), test detail/period.

**4a. Detail hanya menampilkan kartu periode**

- `AppBar(title: Text(current?.budget.displayTitle ?? 'Detail Anggaran'))`.
- Hapus `actions:` beserta `IconButton` `budget_detail_edit` dari `AppBar`.
- Ganti pembacaan data:

```dart
final expenses = ref.watch(
  budgetExpenseHistoryProvider(current.budget.id),
);
```

- `_expenseSection` menerima `BudgetPeriod period` (dari `current.budget.period`) dan `List<String> categories`. Header: `'Riwayat transaksi'` + `${value.length} transaksi`.
- Data: `final groups = groupBudgetLinesByPeriod(lines, period);` Jika kosong → `_EmptyExpenses`. Jika ada → satu `_PeriodCard` per grup. Kartu **tidak** memuat baris transaksi.
- `_PeriodCard` (widget privat baru, menggantikan tampilan daftar di detail):

```dart
class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.group,
    required this.money,
    required this.onTap,
  });

  final BudgetPeriodGroup group;
  final MoneyFormat money;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('budget_period_${group.range.start}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(group.range.label,
                        style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text('${group.lines.length} transaksi',
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Text('-${money.plain(group.total)}',
                  style: theme.textTheme.titleSmall),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
```

- Di `_expenseSection` data branch:

```dart
data: (lines) {
  final groups = groupBudgetLinesByPeriod(lines, period);
  if (groups.isEmpty) return [_EmptyExpenses(categories: categories)];
  return [
    for (final group in groups)
      _PeriodCard(
        group: group,
        money: money,
        onTap: () => _openPeriod(context, current.budget, group),
      ),
  ];
},
```

- Tambah method di `BudgetDetailScreen`:

```dart
void _openPeriod(
  BuildContext context,
  CategoryBudget budget,
  BudgetPeriodGroup group,
) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => BudgetPeriodScreen(
        budgetTitle: budget.displayTitle,
        group: group,
      ),
    ),
  );
}
```

- Hapus `_groupedLines`, `_total`, dan `_ExpenseTile` dari file detail setelah pindah ke layar periode; detail tidak lagi merender baris transaksi.
- `_EmptyExpenses`: hapus frasa `pada periode ini`; kalimat menjadi `Pengeluaran dengan kategori $names akan muncul di sini.`
- Tambah `bottomNavigationBar` hanya bila `current != null`; **tanpa ikon**, teks `Edit`:

```dart
bottomNavigationBar: current == null
    ? null
    : SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('budget_detail_edit'),
              onPressed: () => _edit(context, current.budget),
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
```

- `_edit` tetap; bila form mengembalikan `true` (dihapus), detail ikut `pop`.
- Padding bawah `ListView` tetap `24`; body otomatis berada di atas bottom bar.
- Setelah detail memakai `budgetExpenseHistoryProvider`, hapus kode lama yang tidak terpakai: `BudgetExpenseQuery` di `lib/domain/budget.dart`, `watchExpenses` di `lib/data/budget_repository.dart`, `budgetExpensesProvider` di `lib/data/providers.dart`, dan test `watchExpenses` di `test/data/budget_repository_test.dart`. `grep -rn "BudgetExpenseQuery\|watchExpenses\|budgetExpensesProvider" lib test` harus kosong.

**4b. Layar daftar transaksi satu periode**

Buat `lib/features/budgets/budget_period_screen.dart`:

```dart
class BudgetPeriodScreen extends ConsumerWidget {
  const BudgetPeriodScreen({
    super.key,
    required this.budgetTitle,
    required this.group,
  });

  final String budgetTitle;
  final BudgetPeriodGroup group;
  ...
}
```

- `AppBar(title: Text(group.range.label))`.
- Layar memakai `group` yang dioper (snapshot dari halaman detail); tidak melakukan query ulang/watch provider.
- Body `ListView` padding `EdgeInsets.fromLTRB(16, 16, 16, 24)`:
  - `Text(budgetTitle, style: titleMedium)`.
  - `Text('${group.lines.length} transaksi · -${money.plain(group.total)}', style: bodySmall)`; `money` dari `ref.watch(moneyFormatProvider)`.
  - `const Divider(height: 24)`.
  - `..._groupedLines(context, group.lines, money)` — pindahkan implementasi `_groupedLines`, `_total`, dan `_ExpenseTile` dari detail ke file ini (tetap privat di file baru). Kelompokkan per tanggal, urut seperti `group.lines` (sudah terbaru dulu).
- Tidak ada empty state khusus: kartu periode hanya dibuat bila `lines` tidak kosong. Bila `group.lines` kosong karena data berubah, tampilkan teks `Belum ada transaksi pada periode ini.`

**4c. Test**

- `test/features/budgets/budget_detail_screen_test.dart`:
  - Ganti test `'menampilkan ringkasan dan pembelian per tanggal'`: detail sekarang hanya menampilkan kartu periode, bukan baris transaksi.
  - `budget` konstanta tambah `title: 'Belanja Mingguan'`.
  - Override `budgetExpenseHistoryProvider.overrideWith((ref, _) => Stream.value(lines))`.
  - Ganti ekspektasi `'Detail Anggaran'` menjadi `'Belanja Mingguan'`; tambah `'Riwayat transaksi'`.
  - Beri dua transaksi minggu berbeda (`2026-12-04` judul `Bensin`, `2026-11-25` judul `Kopi`) → kartu `budget_period_2026-11-30` dan `budget_period_2026-11-23` ada; label `'30 Nov – 6 Des 2026'` dan `'23–29 Nov 2026'` tampil; `Bensin`/`Kopi` **tidak** tampil di halaman kartu (baru muncul setelah kartu ditekan).
  - Kartu `2026-11-30` berada di atas `2026-11-23` (`tester.getTopLeft(...).dy`).
  - Tap `budget_period_2026-11-30` → layar periode: AppBar `'30 Nov – 6 Des 2026'`, `Bensin` tampil, `Kopi` **tidak** tampil; `find.byType(BudgetPeriodScreen)` satu.
  - Tap `budget_detail_edit` → `find.text('Ubah Anggaran')`; `find.byIcon(Icons.edit_outlined)` `findsNothing`.
- `test/features/budgets/budget_period_screen_test.dart` (baru): pump `BudgetPeriodScreen` dengan `BudgetPeriodGroup` berisi dua transaksi di dua tanggal; assert judul budget, label rentang, `2 transaksi`, total, header tanggal, dan nominal tiap baris.

### Task 5 — Saran judul/kategori mencari seluruh riwayat

File: `lib/data/providers.dart`, `lib/data/transaction_repository.dart`, `lib/features/transactions/suggestion_chips.dart`, test data/UI.

Akar masalah: `TransactionRepository.watchSuggestions` membatasi hasil ke `SuggestionRules.visibleCount` (8) **sebelum** teks yang diketik difilter; `SuggestionChips` lalu hanya menyaring 8 baris itu. Saran seperti `Gojek` yang jatuh ke peringkat 9+ tidak pernah muncul walau pengguna mengetik `goj`.

**5a. Repository**

- Ubah signature:

```dart
Stream<List<TxSuggestion>> watchSuggestions({
  required String type,
  required TxKind kind,
  String query = '',
}) { ... }
```

- Di dalamnya:

```dart
final typed = query.trim().toLowerCase();
return (_db.select(_db.suggestions)
      ..where((row) {
        final byType =
            row.type.equals(type) & row.kind.equals(kind.storageValue);
        return typed.isEmpty
            ? byType
            : byType & row.name.lower().contains(typed);
      })
      ..orderBy([
        (row) => OrderingTerm.desc(row.useCount),
        (row) => OrderingTerm.desc(row.lastUsedAt),
      ])
      ..limit(SuggestionRules.visibleCount))
    .watch()
    .map(/* pemetaan TxSuggestion yang sudah ada, tidak berubah */);
```

- Filter terjadi di SQL sebelum `limit`, sehingga saran lama tetap ditemukan. `query` kosong mempertahankan perilaku sekarang (8 teratas, UI mengambil 3 saat field kosong).

**5b. Provider**

- `SuggestionQuery` tambah `this.query = ''` dan `final String query;`; ikutkan di `==` dan `hashCode` (`Object.hash(type, kind, query)`).
- `suggestionsProvider` menjadi autoDispose dan meneruskan query:

```dart
final suggestionsProvider = StreamProvider.autoDispose
    .family<List<TxSuggestion>, SuggestionQuery>(
      (ref, query) => ref.watch(transactionRepositoryProvider).watchSuggestions(
        type: query.type,
        kind: query.kind,
        query: query.query,
      ),
    );
```

**5c. Widget chip**

- `SuggestionChips` memakai query saat memanggil provider:

```dart
final suggestions = ref.watch(
  suggestionsProvider(
    SuggestionQuery(type: type, kind: kind, query: query),
  ),
);
```

- Filter `contains` yang ada tetap dipertahankan hanya untuk `fallback` (saran umum layar Scan) dan sebagai pengaman; daftar dari repository sudah terfilter.

**5d. Test**

- `test/data/transaction_repository_test.dart`, grup "saran judul dan kategori": tambah test `query 'goj' menemukan saran di luar 8 teratas`:
  - `addIncome(title: 'Gojek')` lalu `SuggestionRules.visibleCount + 2` judul lain (`Judul0`, `Judul1`, …).
  - Tanpa query: `watchSuggestions(type: titleType, kind: income)` **tidak** memuat `Gojek` (karena kalah `lastUsedAt`).
  - Dengan `query: 'goj'`, `'GOJ'`, dan `' goj '`: hasilnya tepat satu, `Gojek`.
  - Pastikan `query: 'tidak-ada'` menghasilkan list kosong.
- `test/features/transactions/suggestion_chips_test.dart`: tambah parameter opsional `void Function(SuggestionQuery)? onQuery` pada helper `pumpChips`; di override provider panggil `onQuery?.call(query)`. Test baru: pump dengan `query: 'min'` → `captured.query == 'min'`; chip yang tampil tetap `Minuman` (provider override mengembalikan daftar penuh, filter UI bekerja).
- Test lama yang memanggil `watchSuggestions(type:, kind:)` dan `SuggestionQuery(type:, kind:)` tetap sah karena `query` default `''`.

## Critical files & anchors

- `lib/features/transactions/transaction_list_screen.dart` — `_TransactionListScreenState.build`, `Expanded` yang membungkus `entries.when`; jangan sentuh `_WalletFilterBar`.
- `lib/data/db/app_database.dart` — `currentSchemaVersion`, akhir `onUpgrade` setelah blok v4.
- `lib/domain/budget.dart` — `CategoryBudget`, dekat `label`.
- `lib/features/budgets/budget_detail_screen.dart` + `budget_period_screen.dart` (baru) — `Scaffold.appBar`/`bottomNavigationBar`, `_PeriodCard`, `_openPeriod`; `_edit` sudah ada. Pindahkan `_groupedLines`/`_ExpenseTile` ke layar periode.
- `lib/features/budgets/budget_form_screen.dart` — state controller dan urutan field di `ListView`.

## Verification

Jalankan setelah semua edit selesai (bukan di antara edit):

1. Codegen: `dart run build_runner build --delete-conflicting-outputs`.
2. `flutter analyze`.
3. Test terarah:

```bash
flutter test test/features/transactions/transaction_list_screen_test.dart
flutter test test/features/transactions/suggestion_chips_test.dart
flutter test test/data/transaction_repository_test.dart
flutter test test/features/budgets/budget_screen_test.dart
flutter test test/features/budgets/budget_detail_screen_test.dart
flutter test test/features/budgets/budget_period_screen_test.dart
flutter test test/data/budget_repository_test.dart
flutter test test/domain/budget_test.dart
```

4. Bukti perilaku baru (bukan sekadar build):
   - Swipe kiri pada `day_swipe_area` → header tanggal maju satu hari dan daftar berganti; swipe kanan → mundur. Ini diuji di test widget.
   - Ketuk kartu anggaran → halaman berjudul `displayTitle`, berisi chip kategori dan `Riwayat transaksi`; `Ubah Anggaran` **tidak** muncul.
   - Dengan transaksi di dua minggu berbeda, halaman menampilkan dua kartu periode (label rentang, jumlah transaksi, total), kartu periode terbaru di atas; baris transaksi **tidak** tampil di halaman kartu.
   - Tekan kartu periode → layar berjudul rentang periode itu, hanya memuat transaksi periode tersebut (transaksi periode lain tidak tampil).
   - Tap tombol `Edit` di bawah → `Ubah Anggaran`, field `budget_title` berisi judul tersimpan, chip kategori terpilih, nominal, periode; ubah judul lalu Simpan → kartu dan AppBar detail memakai judul baru. Tombol tidak memakai ikon pensil.
   - Judul spasi saja → pesan `Judul wajib diisi.`, tidak ada baris baru.
   - Saran: simpan transaksi berjudul `Gojek`, lalu simpan `SuggestionRules.visibleCount + 2` judul lain; buka form transaksi baru, ketik `goj` di field Judul → chip `Gojek` muncul; ketik `GOJ` → tetap muncul; ketik `tidak-ada` → chip hilang. Ulangi untuk kategori dengan nama yang sama.

5. Migrasi pada data nyata (wajib karena data pengguna sudah v4 dengan 743 transaksi):
   - Nyalakan AVD `Samsung_A14_5G` sesuai `.omp/RULES.md`; jangan `-wipe-data`.
   - `flutter run -d emulator-5554` (debug, keystore sama; data dipertahankan).
   - Cek anggaran lama di tab Anggaran: judul terisi otomatis dari ringkasan kategori lama (contoh data AVD: `Belanja, Transportasi`), bukan kosong/crash; kartu periode muncul dari transaksi lama, bukan hanya periode berjalan.
   - Tarik DB dan hitung: 9 rekening, minimal 743 transaksi, 1 anggaran, `max(schema_migrations.version) = 5`, `TRIM(budgets.title) <> ''`. Jika paket/data hilang, jangan wipe; pulihkan `.local/a14-backup/` lebih dulu.

## Assumptions & contingencies

- Halaman riwayat memuat **semua periode yang punya transaksi**, terbaru di atas; periode kosong tidak dibuatkan kartu. Kartu hanya menampilkan label rentang, jumlah transaksi, dan total; baris transaksi baru muncul setelah kartu ditekan. Kartu mengikuti `BudgetPeriod` anggaran: mingguan → minggu, bulanan → bulan. Ringkasan `terpakai/sisa` di atas tetap khusus periode berjalan.
- Tombol bawah bertulisan tepat `Edit` tanpa ikon.
- Pencarian saran memperluas nama yang dicari, tetapi saran tetap dipisah per jenis transaksi (`income`/`expense`) sesuai SPEC C-3; tidak digabung antarjenis.
- Judul **wajib** untuk anggaran baru/ubahan; baris lama diberi judul dari `budgets.category`. Bila `category` lama kosong, UI memakai fallback `label` lewat `displayTitle`.
- Sinkronisasi Supabase live tidak dapat diuji dari repo; `schema.sql` diperbarui dan `ALTER TABLE` manual dicatat. Bila cloud belum dimigrasi, jangan menyalakan sinkronisasi sampai kolom `title` ada.
- Jika `flutter run` gagal karena tanda tangan berbeda, **jangan** uninstall/`pm clear`; salin DB ke `.local/a14-backup/` lalu pakai build debug bertanda tangan sama seperti aturan emulator.
