import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// Model deteksi belum bisa dipakai (berkas `assets/ml/model.tflite` kosong,
/// rusak, atau belum diganti dengan model hasil training).
class ModelTidakTersedia implements Exception {
  final String pesan;
  const ModelTidakTersedia(this.pesan);

  @override
  String toString() => pesan;
}

/// Hasil satu kali deteksi isyarat tangan.
class HasilDeteksi {
  final String huruf;
  final double keyakinan;

  const HasilDeteksi({required this.huruf, required this.keyakinan});

  int get persen => (keyakinan * 100).round();
}

/// Inferensi model gestur huruf BISINDO.
///
/// Model dilatih atas 126 fitur landmark (2 tangan x 21 titik x 3 koordinat),
/// bukan atas piksel. Karena itu pipeline-nya: foto -> MediaPipe HandLandmarker
/// -> normalisasi fitur -> TFLite. Aturan normalisasi mengikuti `mlwebtest/app.py`:
/// tangan diurutkan dari pergelangan paling kiri, origin = rata-rata pergelangan,
/// scale = rata-rata jarak titik 0-9, tangan kosong diisi nol.
class MlService {
  MlService._();

  static final MlService instance = MlService._();

  /// Model lama (gabungan) dipakai sebagai cadangan bila model baru belum ada.
  static const String _pathModel = 'assets/ml/model.tflite';
  static const String _pathLabel = 'assets/ml/labels.txt';
  static const String _pathModelAlfabet = 'assets/ml/bisindo_alfabet.tflite';
  static const String _pathLabelAlfabet =
      'assets/ml/labels_bisindo_alfabet.txt';
  static const String _pathModelAngka = 'assets/ml/bisindo_angka.tflite';
  static const String _pathLabelAngka = 'assets/ml/labels_bisindo_angka.txt';
  static const String _pathManifestTask = 'assets/mediapipe/manifest.json';
  static const int _jumlahTitik = 21;
  static const int _fiturPerTangan = _jumlahTitik * 3;
  static const int _ukuranFitur = _fiturPerTangan * 2;

  Interpreter? _interpreter;
  Interpreter? _interpreterAlfabet;
  Interpreter? _interpreterAngka;
  HandLandmarker? _landmarker;
  List<String> _labelAlfabet = const [];
  List<String> _labelAngka = const [];
  List<String> _label = const [];
  String? _pesanGagal;
  Future<bool>? _memuat;

  bool get siap =>
      _landmarker != null &&
      (_interpreter != null ||
          _interpreterAlfabet != null ||
          _interpreterAngka != null);
  String? get pesanGagal => _pesanGagal;

  /// Memuat model, label, dan HandLandmarker. Aman dipanggil berulang.
  Future<bool> siapkan() {
    if (siap) return Future.value(true);
    if (_pesanGagal != null) return Future.value(false);
    return _memuat ??= _muat();
  }

  Future<bool> _muat() async {
    try {
      final assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
          .listAssets();
      // Model lama bersifat opsional: model baru bisa dipakai tanpa dia.
      if (assets.contains(_pathModel) && assets.contains(_pathLabel)) {
        try {
          _label = await _bacaLabel(_pathLabel);
          _interpreter = await Interpreter.fromAsset(_pathModel);
        } catch (e) {
          debugPrint('[ML] Model lama dilewati: $e');
          _interpreter?.close();
          _interpreter = null;
        }
      }
      if (assets.contains(_pathModelAlfabet) &&
          assets.contains(_pathLabelAlfabet)) {
        _labelAlfabet = await _bacaLabel(_pathLabelAlfabet);
        _interpreterAlfabet = await Interpreter.fromAsset(_pathModelAlfabet);
      }
      if (assets.contains(_pathModelAngka) &&
          assets.contains(_pathLabelAngka)) {
        _labelAngka = await _bacaLabel(_pathLabelAngka);
        _interpreterAngka = await Interpreter.fromAsset(_pathModelAngka);
      }
      if (_interpreter == null &&
          _interpreterAlfabet == null &&
          _interpreterAngka == null) {
        throw const ModelTidakTersedia(
          'Berkas model TFLite belum ada di assets/ml.',
        );
      }
      // Model .task dibaca langsung dari aset lalu diberikan sebagai byte.
      // Jangan pakai `model:` (VisionModels): ModelStore menaruh berkas kunci
      // di folder aplikasi, dan kunci itu tertinggal bila proses dibunuh saat
      // model sedang disiapkan. Setelah itu setiap pembukaan kamera menunggu
      // kunci basi sampai 10 menit tanpa pesan apa pun.
      _landmarker = await HandLandmarker.create(
        HandLandmarkerOptions(modelBytes: await _bacaModelTask(), numHands: 2),
      );
      return true;
    } catch (e) {
      debugPrint('[ML] Model tidak bisa dimuat: $e');
      _pesanGagal =
          'Model deteksi belum tersedia. Minta berkas model.tflite hasil '
          'training terbaru ke ML Engineer.';
      _interpreter?.close();
      _interpreter = null;
      _interpreterAlfabet?.close();
      _interpreterAlfabet = null;
      _interpreterAngka?.close();
      _interpreterAngka = null;
      return false;
    } finally {
      _memuat = null;
    }
  }

  Future<List<String>> _bacaLabel(String path) async {
    final label = await rootBundle.loadString(path);
    return label
        .split('\n')
        .map((e) => e.trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  /// Byte model MediaPipe `.task` yang ikut dibundel build hook.
  Future<Uint8List> _bacaModelTask() async {
    final manifest =
        jsonDecode(await rootBundle.loadString(_pathManifestTask))
            as Map<String, dynamic>;
    final berkas = (manifest['models'] as List).first['file'] as String;
    final data = await rootBundle.load('assets/mediapipe/$berkas');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  /// Menjalankan inferensi pada foto kamera dan mengembalikan huruf paling
  /// mirip beserta tingkat keyakinan.
  Future<HasilDeteksi> deteksi(
    String pathFoto, {
    required String target,
  }) async {
    final kelasTarget = target.trim().toUpperCase();
    final pakaiAlfabet =
        _interpreterAlfabet != null && RegExp(r'^[A-Z]$').hasMatch(kelasTarget);
    final pakaiAngka =
        !pakaiAlfabet &&
        _interpreterAngka != null &&
        RegExp(r'^\d{1,2}$').hasMatch(kelasTarget);
    final interpreter = pakaiAlfabet
        ? _interpreterAlfabet
        : pakaiAngka
        ? _interpreterAngka
        : _interpreter;
    final label = pakaiAlfabet
        ? _labelAlfabet
        : pakaiAngka
        ? _labelAngka
        : _label;
    final landmarker = _landmarker;
    if (interpreter == null || landmarker == null) {
      throw ModelTidakTersedia(
        _pesanGagal ?? 'Model deteksi belum siap. Jalankan ulang halaman ini.',
      );
    }

    if (!label.contains(kelasTarget)) {
      throw const ModelTidakTersedia(
        'Model kamera untuk kelas ini belum tersedia.',
      );
    }

    final tensorMasukan = interpreter.getInputTensor(0);
    final bentukMasukan = tensorMasukan.shape;
    if (bentukMasukan.length != 2 || bentukMasukan[1] != _ukuranFitur) {
      throw const ModelTidakTersedia(
        'Bentuk masukan model tidak didukung (harus [1, 126]).',
      );
    }

    final hasil = await landmarker.detect(VisionImage.fromFile(pathFoto));
    final fitur = (pakaiAlfabet || pakaiAngka)
        ? _fiturLandmark(hasil)
        : _hitungFitur(hasil);
    if (fitur == null) {
      throw const ModelTidakTersedia(
        'Tangan tidak terdeteksi. Posisikan tangan di tengah bingkai, '
        'pastikan cahaya cukup, lalu coba lagi.',
      );
    }

    final tensorKeluaran = interpreter.getOutputTensor(0);
    final bentuk = tensorKeluaran.shape;
    if (bentuk.length != 2) {
      throw const ModelTidakTersedia(
        'Model ini bukan klasifikasi huruf. Ekspor ulang model klasifikasi '
        'dengan keluaran [1, jumlah kelas].',
      );
    }
    if (bentuk[1] != label.length) {
      throw const ModelTidakTersedia(
        'Jumlah kelas model tidak sama dengan daftar label.',
      );
    }

    final keluaran = List.generate(1, (_) => List.filled(bentuk[1], 0.0));
    interpreter.run([fitur], keluaran);

    final mentah = (keluaran.first as List)
        .cast<num>()
        .map((e) => e.toDouble())
        .toList();
    final peluang = _peluang(mentah);
    var terbaik = 0;
    for (var i = 1; i < peluang.length; i++) {
      if (peluang[i] > peluang[terbaik]) terbaik = i;
    }

    return HasilDeteksi(huruf: label[terbaik], keyakinan: peluang[terbaik]);
  }

  // Format notebook v3: slot kiri lalu kanan, masing-masing relatif ke wrist
  // dan dibagi jarak maksimum tangan itu sendiri. Dipakai model alfabet & angka.
  List<double>? _fiturLandmark(HandLandmarkerResult hasil) {
    final tangan = hasil.handLandmarks;
    if (tangan.isEmpty || tangan.length != hasil.handedness.length) return null;

    final fitur = List<double>.filled(_ukuranFitur, 0);
    final slotTerisi = <int>{};
    for (var i = 0; i < tangan.length; i++) {
      final titik = tangan[i];
      final sisi = hasil.handedness[i].firstOrNull;
      if (titik.length != _jumlahTitik || sisi == null || sisi.score < 0.6) {
        return null;
      }
      final offset = switch (sisi.categoryName) {
        'Left' => 0,
        'Right' => _fiturPerTangan,
        _ => null,
      };
      if (offset == null || !slotTerisi.add(offset)) return null;

      final wrist = titik.first;
      var skala = 0.0;
      for (var j = 0; j < titik.length; j++) {
        final x = titik[j].x - wrist.x;
        final y = titik[j].y - wrist.y;
        final z = titik[j].z - wrist.z;
        final k = offset + j * 3;
        fitur[k] = x;
        fitur[k + 1] = y;
        fitur[k + 2] = z;
        skala = math.max(skala, math.sqrt(x * x + y * y + z * z));
      }
      if (skala > 1e-6) {
        for (var j = offset; j < offset + _fiturPerTangan; j++) {
          fitur[j] /= skala;
        }
      }
    }
    return fitur;
  }

  /// Porting `hitung_fitur` dari `mlwebtest/app.py`.
  List<double>? _hitungFitur(HandLandmarkerResult hasil) {
    final lebar = hasil.imageWidth.toDouble();
    final tinggi = hasil.imageHeight.toDouble();
    if (lebar <= 0 || tinggi <= 0 || hasil.handLandmarks.isEmpty) return null;

    final tangan =
        hasil.handLandmarks
            .map(
              (landmarks) => landmarks
                  .map((lm) => [lm.x * lebar, lm.y * tinggi, lm.z * lebar])
                  .toList(),
            )
            .toList()
          ..sort((a, b) => a[0][0].compareTo(b[0][0]));

    final origin = List<double>.filled(3, 0);
    for (final pts in tangan) {
      for (var k = 0; k < 3; k++) {
        origin[k] += pts[0][k];
      }
    }
    for (var k = 0; k < 3; k++) {
      origin[k] /= tangan.length;
    }

    var totalJarak = 0.0;
    for (final pts in tangan) {
      totalJarak += math.sqrt(
        math.pow(pts[9][0] - pts[0][0], 2) + math.pow(pts[9][1] - pts[0][1], 2),
      );
    }
    final skala = totalJarak / tangan.length;
    if (skala < 1e-6) return null;

    final fitur = <double>[];
    for (final pts in tangan.take(2)) {
      for (final titik in pts) {
        for (var k = 0; k < 3; k++) {
          fitur.add((titik[k] - origin[k]) / skala);
        }
      }
    }
    fitur.addAll(List<double>.filled(_ukuranFitur - fitur.length, 0));
    return fitur.length > _ukuranFitur ? fitur.sublist(0, _ukuranFitur) : fitur;
  }

  /// Keluaran model sudah berupa peluang (softmax di dalam grafik). Bila
  /// totalnya masih berupa skor, normalkan seperti `mlwebtest/app.py`.
  List<double> _peluang(List<double> skor) {
    if (skor.isEmpty) return const [];
    final total = skor.fold<double>(0, (a, b) => a + b);
    if (total > 0 && (total - 1).abs() > 0.05) {
      return skor.map((e) => e / total).toList();
    }
    if (total <= 0) return _softmax(skor);
    return skor;
  }

  List<double> _softmax(List<double> skor) {
    final maks = skor.reduce(math.max);
    final eksp = skor.map((e) => math.exp(e - maks)).toList();
    final total = eksp.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return List.filled(skor.length, 0.0);
    return eksp.map((e) => e / total).toList();
  }

  /// Melepas model dari memori.
  Future<void> tutup() async {
    _interpreter?.close();
    _interpreter = null;
    _interpreterAlfabet?.close();
    _interpreterAlfabet = null;
    _interpreterAngka?.close();
    _interpreterAngka = null;
    final landmarker = _landmarker;
    _landmarker = null;
    await landmarker?.dispose();
  }
}
