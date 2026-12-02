import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_l/services/kuis_service.dart';
import 'package:sign_l/services/profil_service.dart';
import 'package:sign_l/views/home/quiz_page.dart';
import 'package:sign_l/views/widgets/materi_gambar_view.dart';

class _FakeKuisService extends KuisService {
  final List<SoalKuis> soal;
  HasilSimpanKuis nextSaveResult;
  ProgresKuisLokal? savedProgress;
  int saveCalls = 0;
  int? lastSavedScore;
  bool hapusDipanggil = false;

  _FakeKuisService({
    required this.soal,
    this.nextSaveResult = const HasilSimpanKuis(
      saved: true,
      xpEarned: 50,
      pointsEarned: 30,
      streak: 2,
      rewardSynced: true,
    ),
    this.savedProgress,
  });

  @override
  Future<List<SoalKuis>> fetchSoal(String kuisId) async => soal;

  @override
  Future<ProgresKuisLokal?> muatProgresLokal(String kuisId) async =>
      savedProgress;

  @override
  Future<void> simpanProgresLokal({
    required String kuisId,
    required int index,
    required int benar,
    required int? selected,
    required bool checked,
  }) async {
    savedProgress = ProgresKuisLokal(
      index: index,
      benar: benar,
      selected: selected,
      checked: checked,
    );
  }

  @override
  Future<void> hapusProgresLokal(String kuisId) async {
    hapusDipanggil = true;
    savedProgress = null;
  }

  @override
  Future<HasilSimpanKuis> simpanHasilDanReward({
    required String kuisId,
    required int skor,
    int xpReward = 0,
  }) async {
    saveCalls++;
    lastSavedScore = skor;
    if (nextSaveResult.saved) {
      ProfilService.beriTandaBerubah();
    }
    return nextSaveResult;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    HttpOverrides.global = _MockHttpOverrides();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const sampleKuis = KuisInfo(
    id: 'kuis-1',
    materiId: 'materi-1',
    judul: 'Kuis Huruf Dasar',
    deskripsi: 'Latihan huruf A dan B',
    xpReward: 50,
    jumlahSoal: 2,
    sudahDikerjakan: false,
  );

  const sampleSoal = [
    SoalKuis(
      pertanyaan: 'Huruf apa pada gestur pertama?',
      opsi: ['Alfa', 'Beta'],
      jawabanBenar: 'Alfa',
    ),
    SoalKuis(
      pertanyaan: 'Huruf apa pada gestur kedua?',
      opsi: ['Gamma', 'Delta'],
      jawabanBenar: 'Delta',
    ),
  ];

  test('KuisService menyimpan, memuat, dan menghapus progres kuis lokal', () async {
    final service = KuisService();
    expect(await service.muatProgresLokal('k1'), isNull);

    await service.simpanProgresLokal(
      kuisId: 'k1',
      index: 1,
      benar: 1,
      selected: 0,
      checked: true,
    );

    final loaded = await service.muatProgresLokal('k1');
    expect(loaded, isNotNull);
    expect(loaded!.index, 1);
    expect(loaded.benar, 1);
    expect(loaded.selected, 0);
    expect(loaded.checked, isTrue);

    await service.hapusProgresLokal('k1');
    expect(await service.muatProgresLokal('k1'), isNull);
  });

  testWidgets('QuizPage melanjutkan progres tersimpan dan menampilkan reward', (
    WidgetTester tester,
  ) async {
    final fakeService = _FakeKuisService(
      soal: sampleSoal,
      savedProgress: const ProgresKuisLokal(
        index: 1,
        benar: 1,
        selected: null,
        checked: false,
      ),
    );

    final awalNotif = ProfilService.perubahan.value;

    await tester.pumpWidget(
      MaterialApp(
        home: QuizPage(kuis: sampleKuis, service: fakeService),
      ),
    );
    await tester.pumpAndSettle();

    // Langsung melanjutkan dari soal ke-2, bukan mengulang dari soal 1.
    expect(find.text('Huruf apa pada gestur kedua?'), findsOneWidget);

    await tester.tap(find.text('Delta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Periksa Jawaban'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Hasil'));
    await tester.pumpAndSettle();

    expect(fakeService.saveCalls, 1);
    expect(fakeService.lastSavedScore, 100);
    expect(fakeService.hapusDipanggil, isTrue);
    expect(ProfilService.perubahan.value, greaterThan(awalNotif));

    expect(find.text('Lulus!'), findsOneWidget);
    expect(find.text('+50'), findsNWidgets(2));
    expect(find.text('+30'), findsOneWidget);
    expect(find.text('2 hari'), findsOneWidget);
  });

  testWidgets(
    'QuizPage reset _tersimpan saat mengulang kuis setelah gagal & jujur bila gagal simpan',
    (WidgetTester tester) async {
      final fakeService = _FakeKuisService(
        soal: sampleSoal,
        nextSaveResult: const HasilSimpanKuis(
          saved: false,
          errorMessage: 'Koneksi terputus',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: QuizPage(kuis: sampleKuis, service: fakeService),
        ),
      );
      await tester.pumpAndSettle();

      // Jawab salah dua kali agar skor = 0 (< 60 -> Belum Lulus)
      await tester.tap(find.text('Beta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gamma'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat Hasil'));
      await tester.pumpAndSettle();

      expect(fakeService.saveCalls, 1);
      expect(find.text('Belum Lulus'), findsOneWidget);
      expect(
        find.textContaining('Hasil belum tersimpan ke server'),
        findsOneWidget,
      );

      // Tekan Ulangi -> kembali ke soal 1/2 dan coba jawab benar semua.
      fakeService.nextSaveResult = const HasilSimpanKuis(
        saved: true,
        xpEarned: 50,
        pointsEarned: 30,
        streak: 1,
        rewardSynced: true,
      );
      await tester.tap(find.text('Ulangi'));
      await tester.pumpAndSettle();

      expect(find.text('Huruf apa pada gestur pertama?'), findsOneWidget);

      await tester.tap(find.text('Alfa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Delta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat Hasil'));
      await tester.pumpAndSettle();

      // Karena _tersimpan direset pada _ulangi(), percobaan kedua kembali disimpan.
      expect(fakeService.saveCalls, 2);
      expect(fakeService.lastSavedScore, 100);
      expect(find.text('Lulus!'), findsOneWidget);
    },
  );

  testWidgets('MateriGambarView merender FilterQuality.high dan membuka zoom', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MateriGambarView(
            url: 'https://example.com/foto.png',
            judulPratinjau: 'Huruf A',
          ),
        ),
      ),
    );
    await tester.pump();

    final img = tester.widget<Image>(find.byType(Image).first);
    expect(img.filterQuality, FilterQuality.high);
    expect(img.fit, BoxFit.contain);
    expect(find.byIcon(Icons.zoom_out_map_rounded), findsOneWidget);

    await tester.tap(find.byType(MateriGambarView));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('Huruf A'), findsOneWidget);
  });
}

class _MockHttpOverrides extends HttpOverrides {
  static final Uint8List _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );

  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _MockRequest();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockRequest implements HttpClientRequest {
  @override
  final HttpHeaders headers = _MockHeaders();

  @override
  Future<HttpClientResponse> close() async => _MockResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  int get statusCode => 200;

  @override
  int get contentLength => _MockHttpOverrides._png.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([
      _MockHttpOverrides._png,
    ]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
