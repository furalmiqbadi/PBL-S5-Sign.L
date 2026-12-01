import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


import '../../services/kuis_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_ui.dart';
import 'quiz_page.dart';

/// Konten tab Kuis: daftar kuis dari tabel `kuis` di Supabase (yang dikelola
/// lewat halaman admin "Management Kuis").
///
/// Tiap kartu membuka [QuizPage] sesuai `kuis.id`. Kuis yang belum punya soal
/// ditampilkan redup dan tombolnya dinonaktifkan.
/// Konten tab Kuis: daftar kuis nyata dari tabel `kuis` di Supabase.
///
/// Tiap kartu membuka [QuizPage]. Kuis tanpa soal ditampilkan redup dan
/// tombolnya dinonaktifkan.
class KuisPage extends StatefulWidget {
  const KuisPage({super.key});

  @override
  State<KuisPage> createState() => _KuisPageState();
}

/// Data satu kuis untuk ditampilkan di kartu.
class _KuisItem {
  final String id;
  final String judul;
  final int xpReward;
  final int jumlahSoal;
  final String? materi;

  /// User sudah pernah lulus kuis ini (ada hasil dengan skor >= [skorLulus]).
  final bool sudahLulus;

  /// Kuis boleh dibuka (kuis sebelumnya di materi yang sama sudah lulus).
  final bool terbuka;

  const _KuisItem({
    required this.id,
    required this.judul,
    required this.xpReward,
    required this.jumlahSoal,
    required this.materi,
    required this.sudahLulus,
    required this.terbuka,
  });

  /// Sudah punya soal di database.
  bool get punyaSoal => jumlahSoal > 0;

  /// Bisa dimainkan sekarang.
  bool get tersedia => punyaSoal && terbuka;

  /// XP per soal benar (sama dengan perhitungan di [QuizPage]).
  int get totalXp => xpReward * jumlahSoal;

  /// Estimasi durasi: sekitar 1 menit per soal.
  String get durasiText => '±$jumlahSoal mnt';
}

class _KuisPageState extends State<KuisPage> {
  late Future<List<_KuisItem>> _future;
class _KuisPageState extends State<KuisPage> {
  final KuisService _service = KuisService();

  List<KuisInfo> _kuis = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _future = _ambil();
  }

  Future<List<_KuisItem>> _ambil() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    // 1. Daftar kuis
    final List<dynamic> rows = await client
        .from('kuis')
        .select(
            'id, judul, xp_reward, created_at, materi(judul, urutan), soal(count)')
        .eq('tipe', 'kuis');

    // Urutkan: pertama menurut `materi.urutan` (Abjad dulu, lalu Sapaan),
    // lalu menurut waktu dibuat di dalam materi yang sama (A-E, F-J, ...).
    int urutanMateri(dynamic r) {
      final materi = r['materi'];
      return (materi is Map ? materi['urutan'] as int? : null) ?? 1 << 30;
    }

    rows.sort((a, b) {
      final byMateri = urutanMateri(a).compareTo(urutanMateri(b));
      if (byMateri != 0) return byMateri;
      return '${a['created_at']}'.compareTo('${b['created_at']}');
    });

    // 2. Kuis yang sudah lulus oleh user ini
    final lulus = <String>{};
    if (user != null) {
      final List<dynamic> hasil = await client
          .from('hasil_kuis')
          .select('kuis_id')
          .eq('user_id', user.id)
          .gte('skor', skorLulus);
      lulus.addAll(hasil.map((h) => h['kuis_id'] as String));
    }

    // 3. Tentukan kunci berurutan: hanya kuis pertama yang terbuka, kuis
    //    berikutnya terbuka bila kuis sebelumnya sudah lulus.
    //    Kuis tanpa soal dilewati agar tidak memblokir rantai.
    var bolehBuka = true; // apakah kuis berikutnya boleh dibuka?
    final items = <_KuisItem>[];

    for (final r in rows) {
      final m = Map<String, dynamic>.from(r as Map);
      final id = m['id'] as String;
      final soal = m['soal'] as List?;
      final materi = m['materi'];
      final jumlahSoal = (soal?.firstOrNull?['count'] as int?) ?? 0;
      final sudahLulus = lulus.contains(id);

      var terbuka = false;
      if (jumlahSoal > 0) {
        terbuka = bolehBuka;
        bolehBuka = terbuka && sudahLulus;
      }

      items.add(_KuisItem(
        id: id,
        judul: (m['judul'] as String?) ?? 'Kuis',
        xpReward: (m['xp_reward'] as int?) ?? 10,
        jumlahSoal: jumlahSoal,
        materi: materi is Map ? materi['judul'] as String? : null,
        sudahLulus: sudahLulus,
        terbuka: terbuka,
      ));
    }

    return items;
  }

  Future<void> _refresh() async {
    final f = _ambil();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  Future<void> _buka(_KuisItem k) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuizPage(kuisId: k.id)),
    );
    if (mounted) _refresh();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final kuis = await _service.fetchDaftarKuis();
      if (!mounted) return;
      setState(() {
        _kuis = kuis;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is Exception
            ? e.toString().replaceFirst('Exception: ', '')
            : '$e';
      });
    }
  }

  Future<void> _buka(KuisInfo kuis) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuizPage(kuis: kuis)),
    );
    if (mounted) _muat();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_KuisItem>>(
      future: _future,
      builder: (context, snap) {
        final loading = snap.connectionState != ConnectionState.done;
        final daftar = snap.data ?? const <_KuisItem>[];
        final tersedia = daftar.where((k) => k.tersedia).length;

        if (snap.hasError) {
          debugPrint('Gagal memuat daftar kuis: ${snap.error}');
        }

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              _KuisSummaryCard(
                keterangan: loading
                    ? 'Memuat daftar kuis...'
                    : '$tersedia dari ${daftar.length} kuis tersedia untukmu.',
              ),
              const SizedBox(height: 24),
              Text('Kuis per Materi', style: AppTextStyles.titleLarge),
              const SizedBox(height: 12),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (snap.hasError)
                _pesan(
                  'Gagal memuat daftar kuis. Periksa koneksi internet kamu.',
                  aksi: TextButton(
                    onPressed: _refresh,
                    child: const Text('Coba Lagi'),
                  ),
                )
              else if (daftar.isEmpty)
                _pesan('Belum ada kuis.')
              else
                for (var i = 0; i < daftar.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _QuizKuisCard(
                      nomor: '${i + 1}',
                      item: daftar[i],
                      onStart:
                          daftar[i].tersedia ? () => _buka(daftar[i]) : null,
                    ),
                  ),
              const SizedBox(height: 8),
              Text('Evaluasi Akhir', style: AppTextStyles.titleLarge),
              const SizedBox(height: 12),
              const FinalExamCard(),
            ],
          ),
        );
      },
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final bisa = _kuis.where((k) => k.bisaDikerjakan).length;
    final kuisMateri = _kuis.where((k) => !k.isLatihan).toList();
    final latihan = _kuis.where((k) => k.isLatihan).toList();

    return RefreshIndicator(
      onRefresh: _muat,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _RingkasanKuis(tersedia: bisa, total: _kuis.length),
          const SizedBox(height: 24),
          if (_error != null)
            _PesanKartu(
              icon: Icons.cloud_off_rounded,
              title: 'Gagal memuat kuis',
              message: _error!,
              onRetry: _muat,
            )
          else if (_kuis.isEmpty)
            _PesanKartu(
              icon: Icons.quiz_outlined,
              title: 'Belum ada kuis',
              message:
                  'Admin belum menambahkan kuis. Silakan cek kembali nanti.',
              onRetry: _muat,
            )
          else ...[
            if (kuisMateri.isNotEmpty) ...[
              Text('Daftar Ujian', style: AppTextStyles.titleLarge),
              const SizedBox(height: 12),
              ...kuisMateri.map(_kartu),
            ],
            if (latihan.isNotEmpty) ...[
              if (kuisMateri.isNotEmpty) const SizedBox(height: 8),
              Text('Latihan Soal', style: AppTextStyles.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Latihan mandiri dengan soal bergambar atau pilihan jawaban foto.',
                style: AppTextStyles.bodySmall,
              ),
              const SizedBox(height: 12),
              ...latihan.map(_kartu),
            ],
          ],
        ],
      ),
    );
  }

  Widget _kartu(KuisInfo kuis) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _KartuKuis(
        kuis: kuis,
        onStart: kuis.bisaDikerjakan ? () => _buka(kuis) : null,
      ),
    );
  }

  Widget _pesan(String teks, {Widget? aksi}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                teks,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              if (aksi != null) aksi,
            ],
          ),
        ),
      );
}

/// Kartu ringkasan di atas daftar kuis.
class _KuisSummaryCard extends StatelessWidget {
  final String keterangan;

  const _KuisSummaryCard({required this.keterangan});
/// Kartu ringkasan di atas daftar ujian.
class _RingkasanKuis extends StatelessWidget {
  final int tersedia;
  final int total;

  const _RingkasanKuis({required this.tersedia, required this.total});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.primary,
      borderColor: Colors.transparent,
      borderRadius: AppRadii.xl,
      shadows: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.24),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ],
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child:
                const Icon(Icons.quiz_rounded, color: AppColors.textOnPrimary),
            child: const Icon(
              Icons.quiz_rounded,
              color: AppColors.textOnPrimary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UJI PEMAHAMAN',
                  style: AppTextStyles.labelXSmall.copyWith(
                    color: AppColors.textOnPrimary.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kuis & Evaluasi',
                  style: AppTextStyles.titleLarge.copyWith(
                    color: AppColors.textOnPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  keterangan,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textOnPrimary.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu untuk satu kuis dari Supabase.
class _QuizKuisCard extends StatelessWidget {
  final String nomor;
  final _KuisItem item;
  final VoidCallback? onStart;

  const _QuizKuisCard({
    required this.nomor,
    required this.item,
    this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final locked = !item.tersedia;
    final metaColor = locked ? AppColors.textMuted : AppColors.textSecondary;

    final String deskripsi;
    final String labelTombol;
    if (!item.punyaSoal) {
      deskripsi = 'Soal untuk kuis ini belum tersedia.';
      labelTombol = 'Belum Tersedia';
    } else if (!item.terbuka) {
      deskripsi =
          'Selesaikan kuis sebelumnya dengan skor minimal $skorLulus untuk membuka kuis ini.';
      labelTombol = 'Terkunci';
    } else if (item.sudahLulus) {
      deskripsi = 'Kamu sudah lulus kuis ini. Ulangi untuk melatih ingatanmu.';
      labelTombol = 'Ulangi Kuis';
    } else {
      deskripsi =
          'Kerjakan ${item.jumlahSoal} soal pilihan ganda untuk menguji pemahamanmu.';
      labelTombol = 'Mulai Kuis';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: locked ? AppColors.fieldFill : AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: locked
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
/// Kartu satu kuis.
class _KartuKuis extends StatelessWidget {
  final KuisInfo kuis;
  final VoidCallback? onStart;

  const _KartuKuis({required this.kuis, this.onStart});

  @override
  Widget build(BuildContext context) {
    final aktif = onStart != null;
    final metaColor = aktif ? AppColors.textSecondary : AppColors.textMuted;

    return AppCard(
      color: aktif ? null : AppColors.surfaceTonal,
      borderColor: aktif ? AppColors.border : AppColors.surfaceTonal,
      shadows: aktif ? AppShadows.card : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _numberBadge(nomor, !locked),
              const SizedBox(width: 10),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: aktif ? AppColors.pinkSoft : AppColors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  aktif ? Icons.quiz_rounded : Icons.lock_outline_rounded,
                  size: 20,
                  color: aktif ? AppColors.primary : AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.materi ?? 'Kuis $nomor',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelXSmall.copyWith(
                        color: locked ? AppColors.textMuted : AppColors.primary,
                        letterSpacing: 0.4,
                      kuis.judul,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: aktif ? null : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.judul,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleLarge.copyWith(
                        color: locked ? AppColors.textSecondary : null,
                      ),
                    ),
                  ],
                ),
              ),
              if (locked)
                const Icon(Icons.lock, size: 16, color: AppColors.textMuted)
              else if (item.sudahLulus)
                const Icon(Icons.check_circle_rounded,
                    size: 20, color: AppColors.success),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            deskripsi,
            style: AppTextStyles.bodySmall.copyWith(
              color: locked ? AppColors.textMuted : null,
              height: 1.33,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _meta(Icons.quiz_outlined, '${item.jumlahSoal} Soal', metaColor),
              const SizedBox(width: 16),
              _meta(Icons.access_time, item.durasiText, metaColor),
              const SizedBox(width: 16),
              _diamondMeta(
                '+${item.totalXp}',
                locked ? AppColors.textMuted : AppColors.secondary,
                      kuis.sudahDikerjakan
                          ? 'Sudah dikerjakan'
                          : (kuis.bisaDikerjakan
                              ? 'Siap dikerjakan'
                              : 'Belum ada soal'),
                      style: AppTextStyles.labelXSmall.copyWith(
                        color: metaColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _meta(
                      Icons.quiz_outlined,
                      '${kuis.jumlahSoal.clamp(0, SoalKuis.maksSoal)} Soal',
                      metaColor,
                    ),
                    _meta(
                      Icons.bolt_rounded,
                      '+${kuis.xpReward} XP',
                      aktif ? AppColors.tertiary : AppColors.textMuted,
                    ),
                    if (kuis.adaGambar)
                      _meta(
                        Icons.image_outlined,
                        'Bergambar',
                        aktif ? AppColors.secondary : AppColors.textMuted,
                      ),
                  ],
                ),
              ),
              if (kuis.sudahDikerjakan) ...[
                const SizedBox(width: 8),
                const AppStatusBadge(
                  label: 'Selesai',
                  color: AppColors.success,
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: onStart,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                disabledBackgroundColor: AppColors.border,
                disabledForegroundColor: AppColors.textMuted,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    locked
                        ? Icons.lock_outline
                        : (item.sudahLulus
                            ? Icons.replay_rounded
                            : Icons.play_arrow_rounded),
                    aktif
                        ? Icons.play_arrow_rounded
                        : Icons.lock_outline_rounded,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    labelTombol,
                    aktif
                        ? (kuis.isLatihan ? 'Mulai Latihan' : 'Mulai Ujian')
                        : 'Belum Tersedia',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(text, style: AppTextStyles.labelXSmall.copyWith(color: color)),
      ],
    );
  }
}

/// Kartu pesan untuk state error dan kosong.
class _PesanKartu extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  const _PesanKartu({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.surfaceTonal,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.textSecondary, size: 26),
          ),
          const SizedBox(height: 14),
          Text(title, style: AppTextStyles.titleMedium),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(height: 1.5),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Muat ulang'),
          ),
        ],
      ),
    );
  }
}