import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../../services/admin_service.dart';
import '../../services/image_compress_service.dart';

import '../admin/pemilih_kelas_ml.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/app_ui.dart';
import '../widgets/gambar_jaringan.dart';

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
        .select('id, judul, deskripsi');
    return (widget.admin ? query : query.eq('is_published', true)).order(
      'urutan',
    );
  }

  @override
  Widget build(BuildContext context) => _DaftarMateri(
    // Halaman ini berada di belakang navbar (extendBody), FAB perlu dinaikkan.
    navOffset: true,
    rows: _rows,
    onRetry: () => setState(() => _rows = _muat()),
    empty: 'Belum ada materi utama.',
    tambah: widget.admin ? 'Tambah materi utama' : null,
    onTambah: () => _tambahKelompok(context, 'materi', 'Tambah materi utama', {
      'is_published': false,
    }, () => setState(() => _rows = _muat())),
    tambahan: widget.daftarLama == null
        ? null
        : TextButton(
            onPressed: () =>
                _buka(context, 'Daftar materi', widget.daftarLama!),
            child: Text(
              widget.admin
                  ? 'Kelola materi dan kuis lama'
                  : 'Lihat semua materi dan progres',
            ),
          ),
    tile: (row) => _MateriTile(
      title: _judul(row),
      subtitle: row['deskripsi'] as String?,
      icon: Icons.menu_book_outlined,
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
      .select('id, judul, deskripsi')
      .eq('materi_id', widget.materiId)
      .order('urutan');

  @override
  Widget build(BuildContext context) => _DaftarMateri(
    rows: _rows,
    onRetry: () => setState(() => _rows = _muat()),
    empty: 'Belum ada submateri.',
    tambah: widget.admin ? 'Tambah submateri' : null,
    onTambah: () => _tambahKelompok(context, 'bab_materi', 'Tambah submateri', {
      'materi_id': widget.materiId,
    }, () => setState(() => _rows = _muat())),
    tile: (row) => _MateriTile(
      title: _judul(row),
      subtitle: row['deskripsi'] as String?,
      icon: Icons.folder_outlined,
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
  Future<PostgrestList> _muat() => Supabase.instance.client
      .from('isi_materi')
      .select()
      .eq('materi_id', widget.materiId)
      .eq('bab_id', widget.babId)
      .order('urutan');

  void _refresh() => setState(() => _rows = _muat());

  @override
  Widget build(BuildContext context) => _DaftarMateri(
    rows: _rows,
    onRetry: _refresh,
    empty: 'Belum ada pelajaran di submateri ini.',
    tambah: widget.admin ? 'Tambah pelajaran' : null,
    onTambah: () =>
        _bukaPelajaran({'materi_id': widget.materiId, 'bab_id': widget.babId}),
    tile: (row) => _MateriTile(
      title: _judul(row),
      icon: widget.admin ? Icons.edit_outlined : Icons.school_outlined,
      onTap: () => _bukaPelajaran(row),
    ),
  );

  Future<void> _bukaPelajaran(Map<String, dynamic> row) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _DetailPelajaran(row: row, admin: widget.admin),
      ),
    );
    if (mounted && changed == true) _refresh();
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
                () => _error = 'Database perlu diperbarui sebelum kelas ML atau video bisa disimpan.',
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
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pilih(bool video) async {
    setState(() => _pilihMedia = true);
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
      if (mounted) setState(() => _pilihMedia = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gambar = widget.row['gambar_url'] as String?;
    final deskripsi = widget.row['deskripsi'] as String?;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.admin
              ? (_baru ? 'Tambah pelajaran' : 'Edit pelajaran')
              : _judul(widget.row),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!widget.admin && gambar != null && gambar.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  child: Image(
                    image: gambarJaringan(gambar),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Text('Gambar tidak bisa dimuat.'),
                  ),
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
                    Text(
                      widget.admin ? 'Isi pelajaran' : 'Instruksi isyarat',
                      style: AppTextStyles.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (widget.admin) ...[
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
                    ] else
                      Text(
                        deskripsi == null || deskripsi.trim().isEmpty
                            ? 'Instruksi belum ditambahkan.'
                            : deskripsi,
                        style: AppTextStyles.bodyLarge,
                      ),
                  ],
                ),
              ),
              if (widget.admin) ...[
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
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving || _pilihMedia ? null : _save,
                  child: Text(_saving ? 'Menyimpan…' : 'Simpan pelajaran'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoPelajaran extends StatefulWidget {
  const _VideoPelajaran({required this.url});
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
                bottom: AppBottomNavBar.barTopOffset(context) + 28,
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
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    margin: const EdgeInsets.only(bottom: 10),
    borderRadius: AppRadii.md,
    child: ListTile(
      minTileHeight: 60,
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: subtitle == null || subtitle!.trim().isEmpty
          ? null
          : Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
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
