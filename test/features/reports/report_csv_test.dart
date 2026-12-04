import 'package:flutter_test/flutter_test.dart';
import 'package:pencatatan_keuangan/domain/report_breakdown.dart';
import 'package:pencatatan_keuangan/domain/report_range.dart';
import 'package:pencatatan_keuangan/domain/report_summary.dart';
import 'package:pencatatan_keuangan/domain/tx_kind.dart';
import 'package:pencatatan_keuangan/features/reports/report_csv.dart';

ReportSummary _summary() => const ReportSummary(
  income: 300000,
  expense: 125000,
  debt: -5000,
  correction: 2000,
  openingBalance: 1000000,
  closingBalance: 1172000,
  dayCount: 31,
);

ReportLine _expense(int amount, {String? category, String? title}) =>
    ReportLine(
      kind: TxKind.expense,
      amount: -amount,
      category: category,
      title: title,
      date: '2026-10-05',
    );

void main() {
  final range = ReportRange.custom(start: '2026-10-01', end: '2026-10-31');

  test('BOM, header, dan ringkasan memakai titik koma dan angka polos', () {
    final csv = ReportCsv.build(
      range: range,
      summary: _summary(),
      lines: const [],
    );

    expect(csv.startsWith('\uFEFF'), isTrue);
    final rows = csv.split('\r\n');
    expect(rows.first, '\uFEFFBagian;Label;Nominal');
    expect(rows, contains('Ringkasan;Pengeluaran;125000'));
    expect(rows, contains('Ringkasan;Pemasukan;300000'));
    expect(rows, contains('Ringkasan;Selisih;175000'));
    expect(rows, contains('Ringkasan;Hutang Piutang;-5000'));
    expect(rows, contains('Ringkasan;Saldo Awal;1000000'));
    expect(rows, contains('Ringkasan;Sisa Saldo;172000'));
    expect(rows, contains('Ringkasan;Periode;2026-10-01 s.d. 2026-10-31'));
    expect(csv, isNot(contains('Rp')));
  });

  test('rincian kategori dan judul ikut ditulis', () {
    final csv = ReportCsv.build(
      range: range,
      summary: _summary(),
      lines: [
        _expense(100000, category: 'Makanan', title: 'Nasi Goreng'),
        _expense(25000, category: 'Transportasi', title: 'Ojek'),
      ],
    );

    expect(csv, contains('Pengeluaran per Kategori;Makanan;100000'));
    expect(csv, contains('Pengeluaran per Kategori;Transportasi;25000'));
    expect(csv, contains('Pengeluaran per Judul;Nasi Goreng;100000'));
    expect(csv, isNot(contains('Pemasukan per Kategori;')));
  });

  test('label berisi titik koma dan kutip dibungkus dengan benar', () {
    final csv = ReportCsv.build(
      range: range,
      summary: _summary(),
      lines: [_expense(10000, category: 'Makan; "Spesial"', title: 'Menu "A"')],
    );

    expect(
      csv,
      contains('Pengeluaran per Kategori;"Makan; ""Spesial""";10000'),
    );
    expect(csv, contains('Pengeluaran per Judul;"Menu ""A""";10000'));
  });
}
