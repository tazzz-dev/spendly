import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/report_breakdown.dart';
import '../../domain/report_range.dart';
import '../../domain/report_summary.dart';
import '../../domain/tx_kind.dart';

/// Isi dan penyerahan berkas CSV sebuah rekap.
///
/// Tiga kolom tetap: Bagian, Label, Nominal. Nominal ditulis sebagai angka
/// polos tanpa titik dan tanpa `Rp` supaya bisa langsung dijumlahkan di
/// spreadsheet. Pemisahnya titik koma karena Excel berbahasa Indonesia
/// memakainya, dan berkasnya diberi BOM UTF-8 agar huruf beraksen tidak rusak.
///
/// [build] murni supaya isinya bisa diuji tanpa plugin berbagi Android.
class ReportCsv {
  const ReportCsv._();

  static const String delimiter = ';';
  static const String bom = '\uFEFF';
  static const List<String> headers = ['Bagian', 'Label', 'Nominal'];

  /// Membangun seluruh isi CSV: ringkasan, lalu empat rincian.
  static String build({
    required ReportRange range,
    required ReportSummary summary,
    required List<ReportLine> lines,
  }) {
    final rows = <List<String>>[
      headers,
      ['Ringkasan', 'Periode', '${range.start} s.d. ${range.end}'],
      ['Ringkasan', 'Pengeluaran', '${summary.expense}'],
      ['Ringkasan', 'Pemasukan', '${summary.income}'],
      ['Ringkasan', 'Selisih', '${summary.difference}'],
      ['Ringkasan', 'Hutang Piutang', '${summary.debt}'],
      ['Ringkasan', 'Koreksi Saldo', '${summary.correction}'],
      ['Ringkasan', 'Saldo Awal', '${summary.openingBalance}'],
      ['Ringkasan', 'Saldo Akhir', '${summary.closingBalance}'],
      ['Ringkasan', 'Sisa Saldo', '${summary.netMovement}'],
    ];

    _append(
      rows,
      'Pengeluaran per Kategori',
      ReportBreakdown.build(lines: lines, kind: TxKind.expense),
    );
    _append(
      rows,
      'Pemasukan per Kategori',
      ReportBreakdown.build(lines: lines, kind: TxKind.income),
    );
    _append(
      rows,
      'Pengeluaran per Judul',
      ReportBreakdown.build(lines: lines, kind: TxKind.expense, byTitle: true),
    );
    _append(
      rows,
      'Pemasukan per Judul',
      ReportBreakdown.build(lines: lines, kind: TxKind.income, byTitle: true),
    );

    return '$bom${rows.map((row) => row.map(_cell).join(delimiter)).join('\r\n')}\r\n';
  }

  /// Menulis berkas sementara lalu membuka lembar berbagi Android.
  static Future<void> share({
    required ReportRange range,
    required ReportSummary summary,
    required List<ReportLine> lines,
  }) async {
    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}'
      'rekap_${range.start}_${range.end}.csv',
    );
    await file.writeAsString(
      build(range: range, summary: summary, lines: lines),
      flush: true,
    );

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Rekap ${range.label}',
      ),
    );
  }

  static void _append(
    List<List<String>> rows,
    String section,
    List<BreakdownItem> items,
  ) {
    for (final item in items) {
      rows.add([section, item.label, '${item.amount}']);
    }
  }

  /// Membungkus sel hanya bila mengandung pemisah, kutip, atau baris baru.
  static String _cell(String value) {
    final needsQuotes =
        value.contains(delimiter) ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }
}
