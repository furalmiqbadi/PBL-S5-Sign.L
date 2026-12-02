import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profil_service.dart';

/// Progres pengerjaan kuis yang disimpan lokal agar tidak mengulang dari soal 1
/// bila pengguna keluar di tengah kuis.
class ProgresKuisLokal {
  final int index;
  final int benar;
  final int? selected;
  final bool checked;

  const ProgresKuisLokal({
    required this.index,
    required this.benar,
    required this.selected,
    required this.checked,
  });

  Map<String, dynamic> toJson() => {
    'index': index,
    'benar': benar,
    'selected': selected,
    'checked': checked,
  };

  factory ProgresKuisLokal.fromJson(Map<String, dynamic> json) =>
      ProgresKuisLokal(
        index: (json['index'] as num?)?.toInt() ?? 0,
        benar: (json['benar'] as num?)?.toInt() ?? 0,
        selected: (json['selected'] as num?)?.toInt(),
        checked: json['checked'] == true,
      );
}

/// Hasil penyimpanan skor kuis beserta pembaruan reward (XP, Diamond, Streak).
class HasilSimpanKuis {
  final bool saved;
  final int xpEarned;
  final int pointsEarned;
  final int? streak;
  final bool alreadyPassed;
  final bool rewardSynced;
  final String? errorMessage;

  const HasilSimpanKuis({
    required this.saved,
    this.xpEarned = 0,
    this.pointsEarned = 0,
    this.streak,
    this.alreadyPassed = false,
    this.rewardSynced = false,
    this.errorMessage,
  });
}

/// Satu kuis (`kuis`) beserta jumlah soal dan jumlah soal yang sudah dikerjakan
/// pengguna aktif.
class KuisInfo {
  final String id;
  final String materiId;
  final String judul;
  final String deskripsi;
  final int xpReward;
  final int jumlahSoal;
  final bool sudahDikerjakan;

  /// `true` bila minimal satu soal memakai gambar pertanyaan atau opsi gambar.
  final bool adaGambar;

  /// `latihan` untuk latihan soal mandiri, `kuis` untuk kuis materi.
  final String tipe;

  /// Banner kuis dari panel admin, bila ada.
  final String? bannerUrl;

  const KuisInfo({
    required this.id,
    required this.materiId,
    required this.judul,
    required this.deskripsi,
    required this.xpReward,
    required this.jumlahSoal,
    required this.sudahDikerjakan,
    this.adaGambar = false,
    this.tipe = 'kuis',
    this.bannerUrl,
  });

  bool get bisaDikerjakan => jumlahSoal > 0;

  bool get isLatihan => tipe == 'latihan';
}

/// Satu soal dari tabel `soal`.
///
/// Soal bisa berupa teks biasa (`tipe = 'teks'`), pertanyaan bergambar
/// (`gambar_pertanyaan`), atau pilihan jawaban bergambar (`opsi_gambar`).
class SoalKuis {
  /// Batas jumlah soal per pengerjaan; kuis di atas ini dipotong.
  static const int maksSoal = 20;

  final String pertanyaan;
  final List<String> opsi;
  final String jawabanBenar;
  final String? gambarPertanyaan;
  final List<String> opsiGambar;
  final String penjelasan;

  const SoalKuis({
    required this.pertanyaan,
    required this.opsi,
    required this.jawabanBenar,
    this.gambarPertanyaan,
    this.opsiGambar = const [],
    this.penjelasan = '',
  });

  bool get adaGambarPertanyaan =>
      gambarPertanyaan != null && gambarPertanyaan!.isNotEmpty;

  bool get adaOpsiGambar =>
      opsiGambar.isNotEmpty && opsiGambar.any((g) => g.isNotEmpty);

  /// Gambar untuk opsi ke-[index], atau null bila opsi itu hanya teks.
  String? gambarOpsi(int index) {
    if (index < 0 || index >= opsiGambar.length) return null;
    final url = opsiGambar[index].trim();
    return url.isEmpty ? null : url;
  }

  static SoalKuis? fromRow(Map<String, dynamic> row) {
    final pertanyaan = (row['pertanyaan'] as String?)?.trim() ?? '';
    final jawaban = (row['jawaban_benar'] as String?)?.trim() ?? '';
    final opsiRaw = row['opsi'];
    final opsi = opsiRaw is List
        ? opsiRaw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    final gambar = (row['gambar_pertanyaan'] as String?)?.trim();
    final opsiGambarRaw = row['opsi_gambar'];
    final opsiGambar = opsiGambarRaw is List
        ? opsiGambarRaw.map((e) => e.toString()).toList()
        : const <String>[];
    if ((pertanyaan.isEmpty && (gambar == null || gambar.isEmpty)) ||
        jawaban.isEmpty ||
        opsi.isEmpty) {
      return null;
    }
    return SoalKuis(
      pertanyaan: pertanyaan,
      opsi: opsi,
      jawabanBenar: jawaban,
      gambarPertanyaan: (gambar == null || gambar.isEmpty) ? null : gambar,
      opsiGambar: opsiGambar,
      penjelasan: (row['penjelasan'] as String?)?.trim() ?? '',
    );
  }
}

/// Service kuis: daftar kuis per materi, soal satu kuis, dan penyimpanan hasil.
class KuisService {
  final SupabaseClient? _customClient;

  KuisService({SupabaseClient? client}) : _customClient = client;

  SupabaseClient? get _safeClient {
    if (_customClient != null) return _customClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String? get _userId => _safeClient?.auth.currentUser?.id;

  SupabaseClient _requireClient() {
    final client = _safeClient;
    if (client == null) {
      throw Exception(
        'Supabase belum terhubung. Periksa koneksi internet lalu coba lagi.',
      );
    }
    return client;
  }

  /// Mengambil semua kuis beserta jumlah soal nyata dan status pengerjaan.
  Future<List<KuisInfo>> fetchDaftarKuis() async {
    final client = _requireClient();
    try {
      final kuisRows =
          await client.from('kuis').select('*').order('created_at');
      final soalRows = await _selectSoalRingkas(client);

      final jumlahSoal = <String, int>{};
      final kuisBergambar = <String>{};
      for (final row in soalRows) {
        final kuisId = row['kuis_id']?.toString();
        if (kuisId == null) continue;
        jumlahSoal[kuisId] = (jumlahSoal[kuisId] ?? 0) + 1;
        final gambarPertanyaan = (row['gambar_pertanyaan'] as String?)?.trim();
        final opsiGambar = row['opsi_gambar'];
        final adaOpsiGambar = opsiGambar is List &&
            opsiGambar.any((e) => e.toString().trim().isNotEmpty);
        if ((gambarPertanyaan != null && gambarPertanyaan.isNotEmpty) ||
            adaOpsiGambar) {
          kuisBergambar.add(kuisId);
        }
      }

      final dikerjakan = <String>{};
      final userId = _userId;
      if (userId != null) {
        try {
          final hasil = await client
              .from('hasil_kuis')
              .select('kuis_id, skor')
              .eq('user_id', userId);
          for (final row in hasil) {
            final kuisId = row['kuis_id']?.toString();
            final skor = (row['skor'] as num?)?.toInt();
            // Anggap selesai bila nilai lulus (>= 60), atau bila baris tanpa kolom skor.
            if (kuisId != null && (skor == null || skor >= 60)) {
              dikerjakan.add(kuisId);
            }
          }
        } on PostgrestException catch (e) {
          debugPrint('[Kuis] Gagal membaca hasil_kuis: ${e.message}');
        }
      }

      return kuisRows.map((row) {
        final id = row['id'].toString();
        final banner = (row['banner_url'] as String?)?.trim();
        return KuisInfo(
          id: id,
          materiId: row['materi_id']?.toString() ?? '',
          judul: (row['judul'] as String?)?.trim() ?? 'Kuis',
          deskripsi: (row['deskripsi'] as String?)?.trim() ?? '',
          xpReward: (row['xp_reward'] as num?)?.toInt() ?? 0,
          jumlahSoal: jumlahSoal[id] ?? 0,
          sudahDikerjakan: dikerjakan.contains(id),
          adaGambar: kuisBergambar.contains(id),
          tipe: (row['tipe'] as String?) ?? 'kuis',
          bannerUrl: (banner == null || banner.isEmpty) ? null : banner,
        );
      }).toList();
    } on PostgrestException catch (e) {
      debugPrint('[Kuis] Gagal memuat kuis: ${e.message}');
      throw Exception('Gagal memuat kuis: ${e.message}');
    } catch (e) {
      debugPrint('[Kuis] Gagal memuat kuis: $e');
      throw Exception(
        'Tidak dapat memuat kuis. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  /// Membaca ringkasan soal. Kolom media hanya ada setelah patch SQL
  /// dijalankan, jadi bila belum ada (`42703`) baca kolom minimal.
  Future<List<Map<String, dynamic>>> _selectSoalRingkas(
    SupabaseClient client,
  ) async {
    try {
      final rows = await client
          .from('soal')
          .select('kuis_id,gambar_pertanyaan,opsi_gambar');
      return rows;
    } on PostgrestException catch (e) {
      if (e.code != '42703') rethrow;
      final rows = await client.from('soal').select('kuis_id');
      return rows;
    }
  }

  /// Mengambil soal satu kuis. Baris yang tidak lengkap dilewati.
  Future<List<SoalKuis>> fetchSoal(String kuisId) async {
    final client = _requireClient();
    try {
      final rows = await client
          .from('soal')
          .select('*')
          .eq('kuis_id', kuisId)
          .order('urutan')
          .order('created_at')
          .limit(SoalKuis.maksSoal);
      return rows.map(SoalKuis.fromRow).whereType<SoalKuis>().toList();
    } on PostgrestException catch (e) {
      debugPrint('[Kuis] Gagal memuat soal: ${e.message}');
      throw Exception('Gagal memuat soal kuis: ${e.message}');
    } catch (e) {
      debugPrint('[Kuis] Gagal memuat soal: $e');
      throw Exception(
        'Tidak dapat memuat soal. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  String _kunciProgresLokal(String kuisId) =>
      'kuis_progress_${_userId ?? 'anon'}_$kuisId';

  /// Menyimpan posisi soal sementara agar tidak mengulang dari awal bila keluar.
  Future<void> simpanProgresLokal({
    required String kuisId,
    required int index,
    required int benar,
    required int? selected,
    required bool checked,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = ProgresKuisLokal(
        index: index,
        benar: benar,
        selected: selected,
        checked: checked,
      ).toJson();
      await prefs.setString(_kunciProgresLokal(kuisId), jsonEncode(payload));
    } catch (e) {
      debugPrint('[Kuis] Gagal menyimpan progres lokal: $e');
    }
  }

  /// Membaca posisi soal tersimpan untuk [kuisId], bila ada.
  Future<ProgresKuisLokal?> muatProgresLokal(String kuisId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kunciProgresLokal(kuisId));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ProgresKuisLokal.fromJson(decoded);
      }
      if (decoded is Map) {
        return ProgresKuisLokal.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (e) {
      debugPrint('[Kuis] Gagal membaca progres lokal: $e');
    }
    return null;
  }

  /// Menghapus progres sementara setelah kuis selesai atau diulang.
  Future<void> hapusProgresLokal(String kuisId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kunciProgresLokal(kuisId));
    } catch (e) {
      debugPrint('[Kuis] Gagal menghapus progres lokal: $e');
    }
  }

  /// Menyimpan hasil kuis pengguna sekaligus memperbarui XP, Diamond (`points`),
  /// dan Streak (`streak`) lewat RPC `simpan_hasil_kuis_dan_reward`.
  Future<HasilSimpanKuis> simpanHasilDanReward({
    required String kuisId,
    required int skor,
    int xpReward = 0,
  }) async {
    final client = _safeClient;
    final userId = _userId;
    if (client == null || userId == null) {
      return const HasilSimpanKuis(
        saved: false,
        errorMessage: 'Sesi pengguna belum aktif.',
      );
    }

    try {
      final rpcRes = await client.rpc(
        'simpan_hasil_kuis_dan_reward',
        params: {
          'p_kuis_id': kuisId,
          'p_skor': skor,
        },
      );
      await ProfilService().profilSaya(force: true);
      ProfilService.beriTandaBerubah();

      if (rpcRes is Map) {
        final map = Map<String, dynamic>.from(rpcRes);
        return HasilSimpanKuis(
          saved: map['saved'] != false,
          xpEarned: (map['xp_earned'] as num?)?.toInt() ?? 0,
          pointsEarned: (map['points_earned'] as num?)?.toInt() ?? 0,
          streak: (map['streak'] as num?)?.toInt(),
          alreadyPassed: map['already_passed'] == true,
          rewardSynced: true,
        );
      }
      return const HasilSimpanKuis(saved: true, rewardSynced: true);
    } on PostgrestException catch (e) {
      final msg = e.message.toLowerCase();
      final rpcMissing = e.code == 'PGRST202' ||
          e.code == '42883' ||
          msg.contains('simpan_hasil_kuis_dan_reward') ||
          msg.contains('could not find the function');
      if (!rpcMissing) {
        debugPrint('[Kuis] Gagal RPC simpan hasil: ${e.message}');
        return HasilSimpanKuis(saved: false, errorMessage: e.message);
      }
    } catch (e) {
      debugPrint('[Kuis] Kesalahan RPC simpan hasil: $e');
    }

    // Cadangan bila migrasi RPC `simpan_hasil_kuis_dan_reward` belum dijalankan:
    // tetap simpan ke `hasil_kuis` terlebih dahulu.
    try {
      bool alreadyPassed = false;
      try {
        final prev = await client
            .from('hasil_kuis')
            .select('skor')
            .eq('user_id', userId)
            .eq('kuis_id', kuisId);
        for (final r in prev) {
          if (((r['skor'] as num?)?.toInt() ?? 0) >= 60) {
            alreadyPassed = true;
            break;
          }
        }
      } catch (_) {}

      await client.from('hasil_kuis').insert({
        'user_id': userId,
        'kuis_id': kuisId,
        'skor': skor,
      });

      var xpEarned = 0;
      var pointsEarned = 0;
      int? newStreak;
      var rewardSynced = false;

      if (skor >= 60) {
        try {
          final profilRow = await client
              .from('profiles')
              .select('xp, points, streak')
              .eq('id', userId)
              .maybeSingle();
          if (profilRow != null) {
            final curXp = (profilRow['xp'] as num?)?.toInt() ?? 0;
            final curPoints = (profilRow['points'] as num?)?.toInt() ?? 0;
            final curStreak = (profilRow['streak'] as num?)?.toInt() ?? 0;
            if (!alreadyPassed) {
              xpEarned = xpReward > 0 ? xpReward : 10;
              pointsEarned = (xpEarned / 2).round().clamp(5, 9999);
              if (skor == 100) pointsEarned += 5;
            }
            newStreak = curStreak > 0 ? curStreak : 1;
            final updated = await client
                .from('profiles')
                .update({
                  'xp': curXp + xpEarned,
                  'points': curPoints + pointsEarned,
                  'streak': newStreak,
                })
                .eq('id', userId)
                .select('id')
                .maybeSingle();
            rewardSynced = updated != null;
          }
        } catch (e) {
          // RLS pada `profiles` sengaja mencegah UPDATE langsung tanpa RPC.
          debugPrint('[Kuis] Reward butuh RPC Supabase: $e');
        }
      }

      await ProfilService().profilSaya(force: true);
      ProfilService.beriTandaBerubah();

      return HasilSimpanKuis(
        saved: true,
        xpEarned: xpEarned,
        pointsEarned: pointsEarned,
        streak: newStreak,
        alreadyPassed: alreadyPassed,
        rewardSynced: rewardSynced,
      );
    } on PostgrestException catch (e) {
      debugPrint('[Kuis] Gagal menyimpan hasil: ${e.message}');
      return HasilSimpanKuis(saved: false, errorMessage: e.message);
    } catch (e) {
      debugPrint('[Kuis] Gagal menyimpan hasil: $e');
      return HasilSimpanKuis(saved: false, errorMessage: '$e');
    }
  }

  /// Menyimpan hasil kuis pengguna. Mengembalikan `true` bila hasil tersimpan.
  Future<bool> simpanHasil({required String kuisId, required int skor}) async {
    final res = await simpanHasilDanReward(kuisId: kuisId, skor: skor);
    return res.saved;
  }
}
