import 'package:flutter_test/flutter_test.dart';
import 'package:sign_l/views/home/katalog_materi_page.dart';

void main() {
  final materi = [
    {'id': 'm1'},
    {'id': 'm2'},
  ];

  test('melewati bab tanpa pelajaran', () {
    final target = pilihBabLanjut(
      materi: materi,
      babs: [
        {'id': 'b1', 'materi_id': 'm1'},
        {'id': 'b2', 'materi_id': 'm1'},
      ],
      selesai: {'b1'},
      babBerisi: {'b2'},
    );
    expect(target?.babId, 'b2');
    expect(target?.selesai, 0);
    expect(target?.total, 1);
  });

  test('bab kosong tidak mengunci bab berikutnya', () {
    final target = pilihBabLanjut(
      materi: materi,
      babs: [
        {'id': 'b1', 'materi_id': 'm1'},
        {'id': 'b2', 'materi_id': 'm1'},
      ],
      selesai: {},
      babBerisi: {'b2'},
    );
    expect(target?.babId, 'b2');
  });

  test('progres 100 saat semua bab berisi selesai', () {
    final target = pilihBabLanjut(
      materi: materi,
      babs: [
        {'id': 'b1', 'materi_id': 'm1'},
        {'id': 'b2', 'materi_id': 'm1'},
      ],
      selesai: {'b1', 'b2'},
      babBerisi: {'b1', 'b2'},
    );
    expect(target, isNull);
  });

  test('lanjut ke materi kedua setelah materi pertama tamat', () {
    final target = pilihBabLanjut(
      materi: materi,
      babs: [
        {'id': 'b1', 'materi_id': 'm1'},
        {'id': 'b2', 'materi_id': 'm2'},
      ],
      selesai: {'b1'},
      babBerisi: {'b1', 'b2'},
    );
    expect(target?.materiId, 'm2');
    expect(target?.babId, 'b2');
  });
}
