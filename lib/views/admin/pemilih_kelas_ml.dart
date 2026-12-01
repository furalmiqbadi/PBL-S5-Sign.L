import 'package:material_ui/material_ui.dart';

import '../../models/gestur_model.dart';

const _kelasMl = {
  'Huruf': hurufLatihan,
  'Angka': ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10'],
  'Kata': [
    'AIR',
    'APA',
    'BAGAIMANA',
    'BELAJAR',
    'BERANGKAT',
    'CARI',
    'DATANG',
    'DENGAR',
    'DI MANA',
    'HARI',
    'HIJAU',
    'HITAM',
    'INGAT',
    'KAPAN',
    'KELUARGA',
    'KUNING',
    'LAGI',
    'MAAF',
    'MAKAN',
    'MALAM',
    'MENGAPA',
    'MERAH',
    'MOTOR',
    'PAGI',
    'RUMAH',
    'SAYA',
    'SIANG',
    'SIAPA',
    'SORE',
    'TEMAN',
    'TERIMA KASIH',
    'TULI',
  ],
};

class PemilihKelasMl extends StatefulWidget {
  const PemilihKelasMl({
    super.key,
    required this.nilai,
    required this.onChanged,
  });

  final String? nilai;
  final ValueChanged<String?> onChanged;

  @override
  State<PemilihKelasMl> createState() => _PemilihKelasMlState();
}

class _PemilihKelasMlState extends State<PemilihKelasMl> {
  String? _jenis;

  @override
  Widget build(BuildContext context) {
    final nilai = widget.nilai?.toUpperCase();
    final jenis =
        _jenis ??
        _kelasMl.keys.where((k) => _kelasMl[k]!.contains(nilai)).firstOrNull;
    final kelas = _kelasMl[jenis] ?? const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Jenis ML'),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: jenis ?? '',
              isDense: true,
              isExpanded: true,
              items: [
                const DropdownMenuItem(value: '', child: Text('Tanpa kelas')),
                for (final k in _kelasMl.keys)
                  DropdownMenuItem(value: k, child: Text(k)),
              ],
              onChanged: (k) {
                setState(() => _jenis = k);
                widget.onChanged(null);
              },
            ),
          ),
        ),
        if (kelas.isNotEmpty) ...[
          const SizedBox(height: 8),
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Kelas ML'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: kelas.contains(nilai) ? nilai : null,
                hint: const Text('Pilih kelas'),
                isDense: true,
                isExpanded: true,
                items: [
                  for (final k in kelas)
                    DropdownMenuItem(value: k, child: Text(k)),
                ],
                onChanged: widget.onChanged,
              ),
            ),
          ),
        ],
        if (jenis == 'Kata')
          const Text('Latihan kamera kata memerlukan model video.'),
      ],
    );
  }
}
