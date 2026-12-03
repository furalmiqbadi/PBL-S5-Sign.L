import 'dart:math' as math;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../../services/admin_service.dart';
import '../../services/image_compress_service.dart';
import '../../services/materi_service.dart';

import '../admin/pemilih_kelas_ml.dart';
import '../camera/camera_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/app_ui.dart';
import '../widgets/materi_gambar_view.dart';
import 'detail_materi_page.dart';

/// Materi utama, submateri, lalu pelajaran dari skema Sign.L.
class KatalogMateriPage extends StatefulWidget {
  const KatalogMateriPage({super.key, this.admin = false, this.daftarLama});

  final bool admin;
  final Widget? daftarLama;

  @override
  State<KatalogMateriPage> createState() => _KatalogMateriPageState();
}

class _KatalogMateriPageState extends State<KatalogMateriPage> {
  late Future<PostgrestList> _rows = _muat();

  Future<PostgrestList> _muat() async {
    final query = Supabase.instance.client
        .from('materi')
        .select('id, judul, deskripsi, urutan, is_published');
    return (widget.admin ? query : query.eq('is_published', true)).order(
      'urutan',
      ascending: true,
    );
  }

  /// Kurung kurawal wajib: setState tidak boleh menerima callback yang
  /// mengembalikan Future.
  void _muatUlang() {
    setState(() {
      _rows = _muat();
    });
  }

  @override
  Widget build(BuildContext context) => _DaftarMateri(
    // Halaman ini berada di belakang navbar (extendBody), FAB perlu dinaikkan.
    navOffset: true,
    rows: _rows,
    onRetry: _muatUlang,
    empty: 'Belum ada materi utama.',
    tambah: widget.admin ? 'Tambah materi utama' : null,
    onTambah: () => _tambahKelompok(context, 'materi', 'Tambah materi utama', {
      'is_published': false,
    }, _muatUlang),
    tambahan: widget.daftarLama == null
        ? null
        : AppCard(
            padding: EdgeInsets.zero,
            margin: const EdgeInsets.only(top: 4),
            borderRadius: AppRadii.md,
            child: ListTile(
              minTileHeight: 60,
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: const Icon(
                  Icons.folder_open_rounded,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
              ),
              title: Text(
                widget.admin
                    ? 'Kelola materi dan kuis lama'
                    : 'Lihat semua materi dan progres',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  _buka(context, 'Daftar materi', widget.daftarLama!),
            ),
          ),
    tile: (row) => _MateriTile(
      title: _judul(row),
      subtitle: row['deskripsi'] as String?,
      icon: Icons.menu_book_outlined,
      draf: widget.admin && row['is_published'] == false,
      trailing: widget.admin
          ? _menuAdmin(context, 'materi', row, _muatUlang)
          : null,
      onTap: () => _buka(
        context,
        _judul(row),
        _Submateri(materiId: row['id'].toString(), admin: widget.admin),
      ),
    ),
  );
}

class _Submateri extends StatefulWidget {
  const _Submateri({required this.materiId, required this.admin});
  final String materiId;
  final bool admin;

  @override
  State<_Submateri> createState() => _SubmateriState();
}

class _SubmateriState extends State<_Submateri> {
  late Future<PostgrestList> _rows = _muat();
  Future<PostgrestList> _muat() => Supabase.instance.client
      .from('bab_materi')
      .select('id, judul, deskripsi, urutan')
      .eq('materi_id', widget.materiId)
      .order('urutan', ascending: true)
      .order('id', ascending: true);

  void _muatUlang() {
    setState(() {
      _rows = _muat();
    });
  }

  @override
  Widget build(BuildContext context) => !widget.admin
      ? _DaftarBab(materiId: widget.materiId)
      : _DaftarMateri(
    navOffset: true,
    rows: _rows,
    onRetry: _muatUlang,
    empty: 'Belum ada bagian.',
    tambah: widget.admin ? 'Tambah bagian' : null,
    onTambah: () => _tambahKelompok(context, 'bab_materi', 'Tambah bagian', {
      'materi_id': widget.materiId,
    }, _muatUlang),
    tile: (row) => _MateriTile(
      title: _judul(row),
      subtitle: row['deskripsi'] as String?,
      icon: Icons.folder_outlined,
      trailing: _menuAdmin(context, 'bab_materi', row, _muatUlang),
      onTap: () => _buka(
        context,
        _judul(row),
        _Pelajaran(
          materiId: widget.materiId,
          babId: row['id'],
          admin: widget.admin,
        ),
      ),
    ),
  );
}

/// Pengguna: daftar bab bernomor dengan sistem progres dan penguncian berurutan.
/// Bab pertama terbuka, sedangkan bab berikutnya terbuka setelah bab sebelumnya selesai.
class _DaftarBab extends StatefulWidget {
  const _DaftarBab({required this.materiId});
  final String materiId;

  @override
  State<_DaftarBab> createState() => _DaftarBabState();
}

class _DaftarBabState extends State<_DaftarBab> {
  late Future<({
    PostgrestList babs,
    PostgrestList isi,
    Set<String> selesai,
  })> _data = _muat();

  Future<({
    PostgrestList babs,
    PostgrestList isi,
    Set<String> selesai,
  })> _muat() async {
    final client = Supabase.instance.client;

    final babs = await client
        .from('bab_materi')
        .select('id, judul, deskripsi')
        .eq('materi_id', widget.materiId)
        .order('urutan', ascending: true)
        .order('id', ascending: true);

    final isi = await client
        .from('isi_materi')
        .select()
        .eq('materi_id', widget.materiId)
        .order('urutan', ascending: true);

    final userId = client.auth.currentUser?.id;
    Set<String> selesai = {};

    if (userId != null) {
      final progres = await client
          .from('progres_bab')
          .select('bab_id')
          .eq('user_id', userId);

      selesai = progres.map<String>((r) => r['bab_id'].toString()).toSet();
    }

    return (babs: babs, isi: isi, selesai: selesai);
  }

  /// Memuat ulang daftar. Kurung kurawal wajib: setState tidak boleh
  /// menerima callback yang mengembalikan Future.
  void _muatUlang() {
    final baru = _muat();
    setState(() {
      _data = baru;
    });
  }

  Future<void> _mulai(
    Map<String, dynamic> bab,
    List<Map<String, dynamic>> isi,
  ) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _PemutarLatihan(
          rows: isi,
          startIndex: 0,
          materiId: widget.materiId,
          babId: bab['id'],
        ),
      ),
    );

    // Perbarui status bab setelah latihan ditutup.
    if (mounted) _muatUlang();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return FutureBuilder(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final tampil = data == null
            ? const <Map<String, dynamic>>[]
            : data.babs;

        // Bagian terbuka bila semua bagian berisi sebelumnya sudah selesai.
        // Bagian kosong tidak mengunci apa pun.
        final bolehBuka = <String, bool>{};
        var rantaiTerbuka = true;
        if (data != null) {
          for (final b in tampil) {
            final id = b['id'].toString();
            final adaIsi = data.isi.any(
              (r) => r['bab_id'].toString() == id,
            );
            bolehBuka[id] = rantaiTerbuka && adaIsi;
            if (adaIsi && !data.selesai.contains(id)) rantaiTerbuka = false;
          }
        }

        return RefreshIndicator(
          onRefresh: () async {
            final baru = _muat();
            setState(() {
              _data = baru;
            });
            await baru;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              AppBottomNavBar.reservedSpace(context) + 12,
            ),
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('Daftar Bagian', style: AppTextStyles.titleLarge),
                ],
              ),
              const SizedBox(height: 12),

              if (snapshot.connectionState != ConnectionState.done)
                const Center(child: CircularProgressIndicator())
              else if (snapshot.hasError || data == null)
                AppCard(
                  child: Column(
                    children: [
                      const Text('Materi gagal dimuat.'),
                      TextButton(
                        onPressed: _muatUlang,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                )
              else if (tampil.isEmpty)
                AppCard(
                  child: Column(
                    children: [
                      const Text('Belum ada bagian.'),
                      TextButton(
                        onPressed: () => _buka(
                          context,
                          'Materi',
                          DetailMateriPage(materiId: widget.materiId),
                        ),
                        child: const Text('Lihat materi'),
                      ),
                    ],
                  ),
                )
              else
                // Semua bagian ditampilkan agar strukturnya sama dengan admin.
                // Bagian tanpa pelajaran ditandai "Belum ada pelajaran" dan
                // tidak mengunci bagian berikutnya.
                for (var i = 0; i < tampil.length; i++)
                  Builder(
                    builder: (_) {
                      final bab = tampil[i];
                      final id = bab['id'].toString();
                      final isiBab = data.isi
                          .where((r) => r['bab_id'].toString() == id)
                          .toList();
                      final kosong = isiBab.isEmpty;
                      final sudahSelesai = data.selesai.contains(id);

                      return _BabTile(
                        nomor: i + 1,
                        title: _judul(bab),
                        jumlah: isiBab.length,
                        terbuka: bolehBuka[id] ?? false,
                        selesai: sudahSelesai,
                        kosong: kosong,
                        onTap: () => _mulai(bab, isiBab),
                      );
                    },
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _BabTile extends StatelessWidget {
  const _BabTile({
    required this.nomor,
    required this.title,
    required this.jumlah,
    required this.terbuka,
    required this.selesai,
    required this.kosong,
    required this.onTap,
  });

  final int nomor;
  final String title;
  final int jumlah;
  final bool terbuka;
  final bool selesai;
  final bool kosong;
  final VoidCallback onTap;

  String get _keterangan {
    if (selesai) return 'Selesai dipelajari';
    if (kosong) return 'Belum ada pelajaran';
    if (terbuka) return '$jumlah gestur';
    return 'Terkunci';
  }

  IconData get _ikonAkhir {
    if (selesai) return Icons.check_circle_outline;
    if (kosong) return Icons.hourglass_empty_rounded;
    if (terbuka) return Icons.chevron_right;
    return Icons.lock_outline;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.md),
          onTap: kosong ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(
                color: terbuka
                    ? AppColors.primary.withValues(alpha: 0.35)
                    : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: terbuka
                      ? AppColors.pinkSoft
                      : AppColors.surfaceMuted,
                  child: selesai
                      ? const Icon(Icons.check, size: 18, color: AppColors.primary)
                      : Text(
                          '$nomor',
                          style: AppTextStyles.labelMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: terbuka
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.titleSmall.copyWith(
                          color: terbuka
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _keterangan,
                        style: AppTextStyles.labelXSmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _ikonAkhir,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pelajaran extends StatefulWidget {
  const _Pelajaran({
    required this.materiId,
    required this.babId,
    required this.admin,
  });
  final String materiId;
  final Object babId;
  final bool admin;

  @override
  State<_Pelajaran> createState() => _PelajaranState();
}

class _PelajaranState extends State<_Pelajaran> {
  late Future<PostgrestList> _rows = _muat();
  List<Map<String, dynamic>> _data = [];

  Future<PostgrestList> _muat() async {
    final hasil = await Supabase.instance.client
        .from('isi_materi')
        .select()
        .eq('materi_id', widget.materiId)
        .eq('bab_id', widget.babId)
        .order('urutan', ascending: true);
    _data = hasil;
    return hasil;
  }

  void _refresh() {
    setState(() {
      _rows = _muat();
    });
  }

  @override
  Widget build(BuildContext context) => _DaftarMateri(
    navOffset: true,
    rows: _rows,
    onRetry: _refresh,
    empty: 'Belum ada pelajaran di bagian ini.',
    tambah: widget.admin ? 'Tambah pelajaran' : null,
    onTambah: () =>
        _bukaEditor({'materi_id': widget.materiId, 'bab_id': widget.babId}),
    tile: (row) => _MateriTile(
      title: _judul(row),
      icon: widget.admin ? Icons.edit_outlined : Icons.school_outlined,
      onTap: () => widget.admin ? _bukaEditor(row) : _bukaPemutar(row),
    ),
  );

  /// Admin: buka form edit/tambah pelajaran.
  Future<void> _bukaEditor(Map<String, dynamic> row) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _DetailPelajaran(row: row, admin: true),
      ),
    );
    if (mounted && changed == true) _refresh();
  }

  /// Pengguna: buka pemutar latihan mulai dari pelajaran yang diketuk.
  Future<void> _bukaPemutar(Map<String, dynamic> row) async {
    var start = _data.indexWhere((r) => r['id'] == row['id']);
    if (start < 0) start = 0;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _PemutarLatihan(
          rows: _data,
          startIndex: start,
          materiId: widget.materiId,
          babId: widget.babId,
        ),
      ),
    );
  }
}

/// Menyimpan progres materi ke `progres_materi`.
///
/// Jumlah pelajaran yang dihitung selesai = semua pelajaran dari submateri
/// pertama sampai submateri [babId]. Nilai tidak pernah turun, jadi membuka
/// ulang submateri lama tidak menghapus progres yang sudah ada.
Future<void> _simpanProgresBab(String materiId, Object babId) async {
  final client = Supabase.instance.client;
  final userId = client.auth.currentUser?.id;
  if (userId == null) return;
  try {
    final babs = await client
        .from('bab_materi')
        .select('id')
        .eq('materi_id', materiId)
        .order('urutan', ascending: true)
        .order('id', ascending: true);
    final isi = await client
        .from('isi_materi')
        .select('id, bab_id')
        .eq('materi_id', materiId);

    final perBab = <String, int>{};
    for (final r in isi) {
      final k = r['bab_id'].toString();
      perBab[k] = (perBab[k] ?? 0) + 1;
    }

    var sampaiBabIni = 0;
    for (final b in babs) {
      final id = b['id'].toString();
      sampaiBabIni += perBab[id] ?? 0;
      if (id == babId.toString()) break;
    }

    final lama = await client
        .from('progres_materi')
        .select('huruf_dipelajari')
        .eq('user_id', userId)
        .eq('materi_id', materiId)
        .maybeSingle();
    final dipelajari = math.max(
      sampaiBabIni,
      (lama?['huruf_dipelajari'] as num?)?.toInt() ?? 0,
    );

    await MateriService().simpanProgresHuruf(
      materiId: materiId,
      hurufDipelajari: dipelajari,
      totalHuruf: isi.length,
    );
  } catch (_) {
    // Progres bersifat tambahan; gagal menyimpan tidak boleh mengganggu belajar.
  }
}

/// Menandai bab selesai di `progres_bab`. Tabel ini dibaca fungsi database
/// `bab_terbuka()` untuk membuka bab berikutnya. Mengembalikan false jika gagal.
Future<bool> _tandaiBabSelesai(Object babId) async {
  final client = Supabase.instance.client;
  final userId = client.auth.currentUser?.id;
  if (userId == null) return false;
  try {
    final ada = await client
        .from('progres_bab')
        .select('bab_id')
        .eq('user_id', userId)
        .eq('bab_id', babId)
        .maybeSingle();
    if (ada == null) {
      await client.from('progres_bab').insert({
        'user_id': userId,
        'bab_id': babId,
      });
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Pemutar latihan: gambar, instruksi, progress bar, dan tombol
/// Sebelumnya / Coba / Lanjut.
class _PemutarLatihan extends StatefulWidget {
  const _PemutarLatihan({
    required this.rows,
    required this.startIndex,
    required this.materiId,
    required this.babId,
  });
  final List<Map<String, dynamic>> rows;
  final int startIndex;
  final String materiId;
  final Object babId;

  @override
  State<_PemutarLatihan> createState() => _PemutarLatihanState();
}

class _PemutarLatihanState extends State<_PemutarLatihan> {
  late int _index = widget.startIndex.clamp(0, widget.rows.length - 1);
  bool _menyimpan = false;

  Map<String, dynamic> get _row => widget.rows[_index];
  bool get _pertama => _index == 0;
  bool get _terakhir => _index == widget.rows.length - 1;

  String? get _huruf {
    final h = (_row['huruf'] as String?)?.trim().toUpperCase();
    return (h == null || h.isEmpty) ? null : h;
  }

  List<MateriBagian> get _bagian => [
    for (var i = 0; i < widget.rows.length; i++)
      MateriBagian.fromRow({
        'id': widget.rows[i]['id'],
        'urutan': widget.rows[i]['urutan'] ?? i,
        'judul': widget.rows[i]['judul'],
        'isi': widget.rows[i]['deskripsi'],
        'foto_url': widget.rows[i]['gambar_url'],
        'video_url': widget.rows[i]['video_url'],
        'huruf': widget.rows[i]['huruf'],
      }),
  ];

  void _sebelumnya() {
    if (!_pertama) {
      setState(() {
        _index--;
      });
    }
  }

  Future<void> _lanjut() async {
    if (!_terakhir) {
      setState(() {
        _index++;
      });
      return;
    }
    setState(() {
      _menyimpan = true;
    });
    await _simpanProgresBab(widget.materiId, widget.babId);
    final babTersimpan = await _tandaiBabSelesai(widget.babId);
    if (!mounted) return;
    setState(() {
      _menyimpan = false;
    });
    showAppSnackBar(
      context,
      babTersimpan
          ? 'Latihan selesai. Progres tersimpan.'
          : 'Latihan selesai, tapi bab berikutnya gagal dibuka. Cek izin tabel progres_bab.',
      type: babTersimpan ? AppSnackType.success : AppSnackType.error,
    );
    Navigator.of(context).pop(true);
  }

  void _bukaKamera() {
    // Baris latihan lama belum punya kolom `huruf`; kamera tetap dibuka
    // supaya latihan bisa dicoba, target jatuh ke huruf pertama.
    final huruf = _huruf ?? 'A';
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CameraScreen(huruf: huruf, bagian: _bagian),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = widget.rows.length;
    final progres = (_index + 1) / total;
    final gambar = _row['gambar_url'] as String?;
    final video = _row['video_url'] as String?;
    final deskripsi = (_row['deskripsi'] as String?)?.trim() ?? '';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali'),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  if (video != null && video.isNotEmpty) ...[
                    _VideoPelajaran(key: ValueKey(video), url: video),
                    const SizedBox(height: 12),
                  ] else
                    AppCard(
                      child: SizedBox(
                        height: 260,
                        child: Center(
                          child: gambar != null && gambar.isNotEmpty
                              ? Image(
                                  image: gambarJaringan(gambar),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) =>
                                      const Text('Gambar tidak bisa dimuat.'),
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.image_not_supported_outlined,
                                      size: 48,
                                      color: scheme.outline,
                                    ),
                                    const SizedBox(height: 8),
                                    const Text('Belum ada gambar contoh.'),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_judul(_row), style: AppTextStyles.titleLarge),
                        const SizedBox(height: 8),
                        Text(
                          deskripsi.isEmpty
                              ? 'Perhatikan gambar, lalu tirukan posisi jari dan telapak tangan sesuai contoh.'
                              : deskripsi,
                          style: AppTextStyles.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'LATIHAN ${_index + 1} (DARI $total)',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${(progres * 100).round()}%',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progres,
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _pertama || _menyimpan ? null : _sebelumnya,
                      child: const Text('Sebelumnya'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _menyimpan ? null : _bukaKamera,
                      child: const Text('Coba'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _menyimpan ? null : _lanjut,
                      child: Text(
                        _menyimpan
                            ? 'Menyimpan…'
                            : (_terakhir ? 'Selesai' : 'Lanjut'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<int> _urutanBerikutnya(String table, Map<String, dynamic> parent) async {
  var query = Supabase.instance.client.from(table).select('urutan');
  for (final key in ['materi_id', 'bab_id']) {
    if (parent.containsKey(key)) query = query.eq(key, parent[key]);
  }
  final last = await query
      .order('urutan', ascending: false)
      .limit(1)
      .maybeSingle();
  return ((last?['urutan'] as num?)?.toInt() ?? 0) + 1;
}

Future<void> _tambahKelompok(
  BuildContext context,
  String table,
  String title,
  Map<String, dynamic> values,
  VoidCallback refresh,
) async {
  var judul = '';
  final key = GlobalKey<FormState>();
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Form(
        key: key,
        child: TextFormField(
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Judul'),
          onChanged: (value) => judul = value.trim(),
          validator: (_) => judul.isEmpty ? 'Judul wajib diisi.' : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (key.currentState!.validate()) {
              Navigator.pop(dialogContext, judul);
            }
          },
          child: const Text('Tambah'),
        ),
      ],
    ),
  );
  if (name == null || !context.mounted) return;
  try {
    final urutan = await _urutanBerikutnya(table, values);
    await Supabase.instance.client
        .from(table)
        .insert({...values, 'judul': name, 'urutan': urutan})
        .select('id')
        .single();
    if (context.mounted) refresh();
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Gagal menambah materi. Cek izin admin atau coba lagi.',
        type: AppSnackType.error,
      );
    }
  }
}

/// Menu admin untuk satu baris materi/submateri: edit, terbit/draf, hapus.
Widget _menuAdmin(
  BuildContext context,
  String table,
  Map<String, dynamic> row,
  VoidCallback refresh,
) {
  final terbit = row['is_published'] != false;
  return PopupMenuButton<String>(
    icon: const Icon(Icons.more_vert),
    onSelected: (aksi) async {
      switch (aksi) {
        case 'edit':
          await _editKelompok(context, table, row, refresh);
        case 'terbit':
        case 'draf':
          await _setTerbit(context, row, aksi == 'terbit', refresh);
        case 'hapus':
          await _hapusKelompok(context, table, row, refresh);
      }
    },
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'edit', child: Text('Edit')),
      if (table == 'materi')
        PopupMenuItem(
          value: terbit ? 'draf' : 'terbit',
          child: Text(terbit ? 'Jadikan draf' : 'Terbitkan'),
        ),
      const PopupMenuItem(value: 'hapus', child: Text('Hapus')),
    ],
  );
}

Future<void> _setTerbit(
  BuildContext context,
  Map<String, dynamic> row,
  bool terbit,
  VoidCallback refresh,
) async {
  try {
    await Supabase.instance.client
        .from('materi')
        .update({'is_published': terbit})
        .eq('id', row['id']);
    refresh();
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Gagal mengubah status terbit.',
        type: AppSnackType.error,
      );
    }
  }
}

Future<void> _editKelompok(
  BuildContext context,
  String table,
  Map<String, dynamic> row,
  VoidCallback refresh,
) async {
  final judul = TextEditingController(text: row['judul'] as String? ?? '');
  final deskripsi = TextEditingController(
    text: row['deskripsi'] as String? ?? '',
  );
  final urutan = TextEditingController(
    text: '${(row['urutan'] as num?)?.toInt() ?? 1}',
  );
  var terbit = row['is_published'] != false;
  final simpan = await showDialog<bool>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        title: Text(
          table == 'materi' ? 'Edit materi' : 'Edit bagian',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: judul,
                decoration: const InputDecoration(labelText: 'Judul'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: deskripsi,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: urutan,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Urutan'),
              ),
              if (table == 'materi')
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Terbitkan untuk pengguna'),
                  value: terbit,
                  onChanged: (v) => setState(() => terbit = v),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (judul.text.trim().isEmpty) return;
              Navigator.pop(dialog, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
  if (simpan != true || !context.mounted) return;
  try {
    await Supabase.instance.client
        .from(table)
        .update({
          'judul': judul.text.trim(),
          'deskripsi': deskripsi.text.trim(),
          'urutan': int.tryParse(urutan.text.trim()) ?? 1,
          if (table == 'materi') 'is_published': terbit,
        })
        .eq('id', row['id']);
    refresh();
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Gagal menyimpan. Cek izin admin.',
        type: AppSnackType.error,
      );
    }
  }
}

Future<void> _hapusKelompok(
  BuildContext context,
  String table,
  Map<String, dynamic> row,
  VoidCallback refresh,
) async {
  final yakin = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Hapus?'),
      content: Text('"${_judul(row)}" akan dihapus permanen.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  if (yakin != true || !context.mounted) return;
  try {
    await Supabase.instance.client.from(table).delete().eq('id', row['id']);
    refresh();
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Gagal menghapus. Hapus pelajaran/submateri di dalamnya dulu.',
        type: AppSnackType.error,
      );
    }
  }
}

/// Form admin untuk menambah/mengubah satu pelajaran.
class _DetailPelajaran extends StatefulWidget {
  const _DetailPelajaran({required this.row, required this.admin});
  final Map<String, dynamic> row;
  final bool admin;

  @override
  State<_DetailPelajaran> createState() => _DetailPelajaranState();
}

class _DetailPelajaranState extends State<_DetailPelajaran> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.row['judul'] as String?,
  );
  late final _description = TextEditingController(
    text: widget.row['deskripsi'] as String?,
  );
  late String? _fotoUrl = widget.row['gambar_url'] as String?;
  late String? _videoUrl = widget.row['video_url'] as String?;
  XFile? _media;
  bool _video = false;
  bool _pilihMedia = false;
  bool get _baru => widget.row['id'] == null;
  late String? _kelas = widget.row['huruf'] as String?;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final media = _media;
      final table = Supabase.instance.client.from('isi_materi');
      if (!widget.row.containsKey('video_url') &&
          (_kelas != null || _videoUrl != null || (media != null && _video))) {
        try {
          await table.select('huruf, video_url').limit(0);
        } on PostgrestException catch (error) {
          if (error.code == '42703' || error.code == 'PGRST204') {
            if (mounted) {
              setState(
                () => _error =
                    'Database perlu diperbarui sebelum kelas ML atau video bisa disimpan.',
              );
            }
            return;
          }
          rethrow;
        }
      }
      if (media != null) {
        final path = _video
            ? media.path
            : await ImageCompressService.toJxlUnder1Mb(media.path);
        final url = await AdminService().unggahMedia(path, isVideo: _video);
        _fotoUrl = _video ? null : url;
        _videoUrl = _video ? url : null;
        _media = null;
      }
      final values = {
        'judul': _title.text.trim(),
        'deskripsi': _description.text.trim(),
        'gambar_url': _fotoUrl,
        if (widget.row.containsKey('video_url') || _videoUrl != null)
          'video_url': _videoUrl,
        if (widget.row.containsKey('huruf') || _kelas != null) 'huruf': _kelas,
      };
      if (_baru) {
        final parent = {
          'materi_id': widget.row['materi_id'],
          'bab_id': widget.row['bab_id'],
        };
        final urutan = await _urutanBerikutnya('isi_materi', parent);
        await table
            .insert({...parent, ...values, 'urutan': urutan})
            .select('id')
            .single();
      } else {
        await table
            .update(values)
            .eq('id', widget.row['id'])
            .select('id')
            .single();
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Pelajaran gagal disimpan. Cek izin admin atau coba lagi.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _pilih(bool video) async {
    setState(() {
      _pilihMedia = true;
    });
    try {
      final picker = ImagePicker();
      final result = video
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(source: ImageSource.gallery, maxWidth: 1920);
      if (!mounted || result == null) return;
      if (video && !result.name.toLowerCase().endsWith('.mp4')) {
        showAppSnackBar(
          context,
          'Pilih video berformat MP4.',
          type: AppSnackType.warning,
        );
        return;
      }
      setState(() {
        _media = result;
        _video = video;
      });
    } catch (_) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Galeri tidak bisa dibuka.',
          type: AppSnackType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _pilihMedia = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_baru ? 'Tambah pelajaran' : 'Edit pelajaran')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!widget.admin && _fotoUrl != null && _fotoUrl!.isNotEmpty) ...[
                MateriGambarView(
                  url: _fotoUrl!,
                  judulPratinjau: _judul(widget.row),
                ),
                const SizedBox(height: 12),
              ],
              if (!widget.admin && _videoUrl != null) ...[
                _VideoPelajaran(url: _videoUrl!),
                const SizedBox(height: 12),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Isi pelajaran', style: AppTextStyles.titleLarge),
                    const SizedBox(height: 12),
                    TextFormField(
                      enabled: !_saving,
                      controller: _title,
                      decoration: const InputDecoration(
                        labelText: 'Judul pelajaran',
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Judul wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      enabled: !_saving,
                      controller: _description,
                      minLines: 3,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Instruksi isyarat',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Target deteksi', style: AppTextStyles.titleLarge),
                    const SizedBox(height: 12),
                    IgnorePointer(
                      ignoring: _saving,
                      child: PemilihKelasMl(
                        nilai: _kelas,
                        onChanged: (value) => setState(() => _kelas = value),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Contoh isyarat', style: AppTextStyles.titleLarge),
                    const SizedBox(height: 8),
                    const Text(
                      'Pilih satu foto atau video. Media baru menggantikan contoh sebelumnya.',
                    ),
                    const SizedBox(height: 12),
                    if (_media != null)
                      Text(_media!.name)
                    else if (_fotoUrl != null)
                      const Text('Foto tersimpan')
                    else if (_videoUrl != null)
                      const Text('Video tersimpan'),
                    OutlinedButton.icon(
                      onPressed: _saving || _pilihMedia
                          ? null
                          : () => _pilih(false),
                      icon: const Icon(Icons.photo_outlined),
                      label: const Text('Pilih foto'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _saving || _pilihMedia
                          ? null
                          : () => _pilih(true),
                      icon: const Icon(Icons.video_library_outlined),
                      label: const Text('Pilih video MP4'),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving || _pilihMedia ? null : _save,
                child: Text(_saving ? 'Menyimpan…' : 'Simpan pelajaran'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoPelajaran extends StatefulWidget {
  const _VideoPelajaran({super.key, required this.url});
  final String url;
  @override
  State<_VideoPelajaran> createState() => _VideoPelajaranState();
}

class _VideoPelajaranState extends State<_VideoPelajaran> {
  late final _controller = VideoPlayerController.networkUrl(
    Uri.parse(widget.url),
  );
  late final _ready = _controller.initialize();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Video tidak bisa dimuat.');
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      return ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: _controller,
        builder: (context, value, _) => Column(
          children: [
            AspectRatio(
              aspectRatio: value.aspectRatio,
              child: VideoPlayer(_controller),
            ),
            TextButton(
              onPressed: value.isPlaying ? _controller.pause : _controller.play,
              child: Text(value.isPlaying ? 'Jeda' : 'Putar video'),
            ),
          ],
        ),
      );
    },
  );
}

class _DaftarMateri extends StatelessWidget {
  const _DaftarMateri({
    required this.rows,
    required this.onRetry,
    required this.empty,
    required this.tile,
    this.tambahan,
    this.tambah,
    this.onTambah,
    this.navOffset = false,
  });
  final Future<PostgrestList> rows;
  final VoidCallback onRetry;
  final String empty;
  final Widget Function(Map<String, dynamic>) tile;
  final Widget? tambahan;
  final String? tambah;
  final VoidCallback? onTambah;
  final bool navOffset;

  @override
  Widget build(BuildContext context) {
    final daftar = FutureBuilder<PostgrestList>(
      future: rows,
      builder: (context, snapshot) => ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          AppBottomNavBar.reservedSpace(context) + 12,
        ),
        children: [
          if (snapshot.connectionState != ConnectionState.done)
            const Center(child: CircularProgressIndicator())
          else if (snapshot.hasError)
            AppCard(
              child: Column(
                children: [
                  const Text('Materi gagal dimuat.'),
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          else if (snapshot.data!.isEmpty)
            AppCard(child: Text(empty))
          else
            for (final row in snapshot.data!) tile(row),
          if (tambahan != null) tambahan!,
        ],
      ),
    );
    if (tambah == null) return daftar;
    final fab = AppFab(label: tambah!, onPressed: onTambah);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: navOffset
          ? Padding(
              padding: EdgeInsets.only(
                bottom: AppBottomNavBar.barTopOffset(context) + 56,
              ),
              child: fab,
            )
          : fab,
      body: daftar,
    );
  }
}

class _MateriTile extends StatelessWidget {
  const _MateriTile({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.onTap,
    this.draf = false,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool draf;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    margin: const EdgeInsets.only(bottom: 10),
    borderRadius: AppRadii.md,
    child: ListTile(
      minTileHeight: 60,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.pinkSoft,
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        child: Icon(icon, size: 22, color: AppColors.primary),
      ),
      title: Row(
        children: [
          Flexible(child: Text(title)),
          if (draf) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              child: const Text(
                'Draf',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.warning,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: subtitle == null || subtitle!.trim().isEmpty
          ? null
          : Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

String _judul(Map<String, dynamic> row) =>
    (row['judul'] as String?)?.trim().isNotEmpty == true
    ? (row['judul'] as String).trim()
    : 'Tanpa judul';

void _buka(BuildContext context, String title, Widget child) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: child,
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// TAMBAHAN (kode di atas tidak diubah)
// ---------------------------------------------------------------------------

/// Membuka daftar bagian satu materi dari halaman lain (mis. tab Materi yang
/// menampilkan ringkasan progres). Alurnya sama dengan mengetuk kartu materi:
/// bagian -> pelajaran -> pemutar dengan tes foto.
void bukaBagianMateri(
  BuildContext context, {
  required String materiId,
  required String judul,
}) {
  _buka(context, judul, _Submateri(materiId: materiId, admin: false));
}

/// Bab tujuan "lanjut belajar": bab pertama yang belum selesai, hanya pada
/// materi terbit dan hanya bab yang punya pelajaran.
typedef BabLanjut = ({String materiId, Object babId, int selesai, int total});

/// Aturan tunggal untuk beranda, katalog, dan tombol "Lanjut belajar".
///
/// Bab kosong dilewati, bukan dijadikan target dan bukan penghalang: bab
/// tanpa pelajaran tidak pernah bisa ditandai selesai, jadi kalau ikut dihitung
/// semua bab sesudahnya akan terkunci selamanya.
BabLanjut? pilihBabLanjut({
  required List<Map<String, dynamic>> materi,
  required List<Map<String, dynamic>> babs,
  required Set<String> selesai,
  required Set<String> babBerisi,
}) {
  for (final m in materi) {
    final materiId = m['id'].toString();
    final milik = babs
        .where(
          (b) =>
              b['materi_id'].toString() == materiId &&
              babBerisi.contains(b['id'].toString()),
        )
        .toList();
    if (milik.isEmpty) continue;
    final selesaiBab = milik
        .where((b) => selesai.contains(b['id'].toString()))
        .length;
    for (final b in milik) {
      if (selesai.contains(b['id'].toString())) continue;
      return (
        materiId: materiId,
        babId: b['id'] as Object,
        selesai: selesaiBab,
        total: milik.length,
      );
    }
  }
  return null;
}

/// Dipanggil tombol "Lanjut belajar" di beranda.
///
/// Membaca `progres_bab`, mencari bab pertama yang belum selesai (materi
/// diurutkan menurut `urutan`, hanya yang `is_published`), lalu langsung
/// membuka pemutar latihan bab itu. Aturan ini sama dengan penguncian di
/// `_DaftarBab`: bab berikutnya baru terbuka setelah bab sebelumnya selesai.
/// Bila semua bab sudah selesai, katalog materi dibuka.
Future<void> bukaLanjutBelajar(BuildContext context) async {
  final client = Supabase.instance.client;
  try {
    final materi = await client
        .from('materi')
        .select('id')
        .eq('is_published', true)
        .order('urutan', ascending: true);
    final babs = await client
        .from('bab_materi')
        .select('id, materi_id')
        .order('urutan', ascending: true)
        .order('id', ascending: true);
    final semuaIsi = await client.from('isi_materi').select('bab_id');

    final userId = client.auth.currentUser?.id;
    var selesai = <String>{};
    if (userId != null) {
      final progres = await client
          .from('progres_bab')
          .select('bab_id')
          .eq('user_id', userId);
      selesai = progres.map<String>((r) => r['bab_id'].toString()).toSet();
    }

    final target = pilihBabLanjut(
      materi: materi,
      babs: babs,
      selesai: selesai,
      babBerisi: semuaIsi.map((r) => r['bab_id'].toString()).toSet(),
    );

    if (!context.mounted) return;

    if (target == null) {
      showAppSnackBar(
        context,
        'Semua bagian sudah selesai. Kamu bisa mengulang dari daftar materi.',
        type: AppSnackType.success,
      );
      _buka(context, 'Materi', const KatalogMateriPage());
      return;
    }

    final isi = await client
        .from('isi_materi')
        .select()
        .eq('materi_id', target.materiId)
        .eq('bab_id', target.babId)
        .order('urutan', ascending: true);
    if (!context.mounted) return;

    if (isi.isEmpty) {
      showAppSnackBar(
        context,
        'Belum ada pelajaran di bab ini.',
        type: AppSnackType.warning,
      );
      return;
    }

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _PemutarLatihan(
          rows: isi,
          startIndex: 0,
          materiId: target.materiId,
          babId: target.babId,
        ),
      ),
    );
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        'Materi gagal dimuat. Coba lagi.',
        type: AppSnackType.error,
      );
    }
  }
}