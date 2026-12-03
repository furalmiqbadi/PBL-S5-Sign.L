import 'package:material_ui/material_ui.dart';

import 'section_header.dart';

/// Header tab Materi dan Kuis.
///
/// Statistik (streak, XP, poin) sengaja hanya tampil di Beranda supaya header
/// tab tetap ringan dan tidak mengulang angka yang sama.
class MateriHeader extends StatelessWidget {
  /// Judul halaman.
  final String title;

  const MateriHeader({super.key, this.title = 'Materi'});

  @override
  Widget build(BuildContext context) => SectionHeader(title: title);
}
