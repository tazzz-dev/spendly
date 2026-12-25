import 'package:flutter/material.dart';

/// Baris navigasi halaman untuk daftar kartu yang dipotong per halaman.
///
/// Ditampilkan di bawah daftar: `Halaman 1 dari 3` dengan tombol sebelumnya dan
/// berikutnya. Menggeser daftar juga berpindah halaman; lihat layar pemakainya.
class PaginationFooter extends StatelessWidget {
  const PaginationFooter({
    super.key,
    required this.page,
    required this.pageCount,
    required this.onPrevious,
    required this.onNext,
  });

  /// Halaman berjalan, 1-based.
  final int page;

  /// Jumlah halaman, minimal 1.
  final int pageCount;

  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canPrevious = page > 1;
    final canNext = page < pageCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            key: const Key('page_previous'),
            tooltip: 'Halaman sebelumnya',
            onPressed: canPrevious ? onPrevious : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Halaman $page dari $pageCount',
              key: const Key('page_label'),
              style: theme.textTheme.bodySmall,
            ),
          ),
          IconButton(
            key: const Key('page_next'),
            tooltip: 'Halaman berikutnya',
            onPressed: canNext ? onNext : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
