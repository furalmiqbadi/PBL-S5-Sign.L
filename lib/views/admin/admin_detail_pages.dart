import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/admin_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/app_ui.dart';
import 'wizard_kuis_page.dart';
import 'wizard_materi_page.dart';

// ============================================================
// Helper bersama
// ============================================================

void toast(BuildContext context, String msg,
    {AppSnackType type = AppSnackType.info}) {
  showAppSnackBar(context, msg, type: type);
}

Widget adminPage({
  required BuildContext context,
  required String title,
  required String subtitle,
  required Widget child,
  List<Widget> actions = const [],
  bool embedded = false,
}) {
  final isi = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: Text(
          subtitle,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ),
      const Divider(height: 1, color: AppColors.border),
      Expanded(child: child),
    ],
  );
  if (embedded) return isi;
  return Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: const BackButton(color: AppColors.textPrimary),
      title: Text(title, style: AppTextStyles.headlineSmall),
      actions: actions,
    ),
    body: isi,
  );
}

Widget itemCard({
  required Widget child,
  EdgeInsets margin = const EdgeInsets.fromLTRB(16, 8, 16, 0),
}) {
  return AppCard(
    margin: margin,
    padding: const EdgeInsets.all(14),
    borderRadius: AppRadii.md,
    child: child,
  );
}

Widget actionBtn(String label, Color color, VoidCallback onTap) {
  return OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color.withValues(alpha: 0.5)),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      minimumSize: const Size(0, 44),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
    ),
    child: Text(label),
  );
}

/// Pembungkus state loading / error / tabel belum siap / kosong / data siap.
Widget adminAsync<T>({
  required bool loading,
  required String? error,
  required bool tabelSiap,
  required List<T> data,
  required VoidCallback onRetry,
  required Widget Function(List<T> data) builder,
  String emptyTitle = 'Belum ada data',
  String emptyMessage = 'Belum ada data untuk ditampilkan saat ini.',
}) {
  if (loading) {
    return const Center(child: CircularProgressIndicator());
  }
  if (error != null) {
    return _PesanState(
      icon: Icons.cloud_off_rounded,
      title: 'Gagal memuat data',
      message: error,
      actionLabel: 'Muat ulang',
      onAction: onRetry,
    );
  }
  if (!tabelSiap) {
    return const _PesanState(
      icon: Icons.storage_rounded,
      title: 'Tabel belum tersedia',
      message:
          'Jalankan file supabase/patch_signl_backend.sql di SQL Editor Supabase '
          'agar modul ini bisa dipakai.',
    );
  }
  if (data.isEmpty) {
    return _PesanState(
      icon: Icons.inbox_rounded,
      title: emptyTitle,
      message: emptyMessage,
      actionLabel: 'Muat ulang',
      onAction: onRetry,
    );
  }
  return builder(data);
}

class _PesanState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _PesanState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 1. LAPORAN PENGGUNA
// ============================================================

class LaporanPenggunaPage extends StatefulWidget {
  /// `true` bila ditampilkan di dalam tab shell admin (tanpa Scaffold/AppBar).
  final bool embedded;

  const LaporanPenggunaPage({super.key, this.embedded = false});

  @override
  State<LaporanPenggunaPage> createState() => _LaporanPenggunaPageState();
}

class _LaporanPenggunaPageState extends State<LaporanPenggunaPage> {
  final AdminService _service = AdminService();

  AdminList<LaporanItem> _list = AdminList.kosongBelumSiap.cast();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.fetchLaporan();
      if (!mounted) return;
      setState(() => _list = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _aksi(LaporanItem laporan, String status, String log) async {
    final label = switch (status) {
      'dihapus' => 'Hapus konten laporan ini?',
      'dibanned' => 'Blokir pengguna yang dilaporkan?',
      _ => 'Abaikan laporan ini?',
    };
    final ok = await showAppDialog(
      context,
      title: label,
      message: '"${laporan.alasan}" — ${laporan.terlapor}',
      icon: Icons.flag_rounded,
      iconColor:
          status == 'diabaikan' ? AppColors.textSecondary : AppColors.danger,
      confirmLabel: 'Lanjutkan',
      isDestructive: status != 'diabaikan',
    );
    if (ok != true) return;
    try {
      await _service.ubahStatusLaporan(laporan.id, status);
      await _service.catatLog(log);
      if (!mounted) return;
      toast(context, 'Laporan diperbarui.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  Future<void> _balas(LaporanItem laporan, String template) async {
    final input =
        await _dialogBalasTemplate(context, laporan, template: template);
    if (input == null || !mounted) return;
    try {
      await _service.balasLaporan(
        laporan: laporan,
        template: input.$1,
        alasan: input.$2,
      );
      if (!mounted) return;
      toast(context, 'Balasan terkirim ke chat pelapor.',
          type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return adminPage(
      context: context,
      title: 'Laporan Pengguna',
      subtitle: '${_list.data.length} laporan terdaftar',
      embedded: widget.embedded,
      child: RefreshIndicator(
        onRefresh: _muat,
        child: adminAsync<LaporanItem>(
          loading: _loading,
          error: _error,
          tabelSiap: _list.tabelTersedia || _loading,
          data: _list.data,
          onRetry: _muat,
          emptyTitle: 'Belum ada laporan',
          emptyMessage: 'Tidak ada laporan pengguna yang masuk.',
          builder: (data) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: data.length,
            itemBuilder: (context, i) {
              final l = data[i];
              final selesai = l.status != 'baru';
              return itemCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.pinkSoft,
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: const Icon(Icons.person_rounded,
                              size: 18, color: AppColors.primary),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${l.terlapor} dilaporkan oleh ${l.pelapor}',
                                style: AppTextStyles.labelMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                l.waktu,
                                style: AppTextStyles.labelSmall
                                    .copyWith(color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        AppStatusBadge(
                          label: selesai ? l.status : l.alasan,
                          color: selesai
                              ? AppColors.textSecondary
                              : AppColors.danger,
                          backgroundColor: selesai
                              ? AppColors.surfaceMuted
                              : AppColors.dangerSoft,
                        ),
                      ],
                    ),
                    if (l.detail.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Text(l.detail, style: AppTextStyles.bodySmall),
                      ),
                    ],
                    if (!selesai) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          actionBtn(
                            'Hapus Konten',
                            AppColors.danger,
                            () => _aksi(l, 'dihapus',
                                'Menghapus konten laporan milik ${l.terlapor}'),
                          ),
                          actionBtn(
                            'Banned 7 Hari',
                            AppColors.tertiary,
                            () => _aksi(l, 'dibanned',
                                'Memblokir ${l.terlapor} selama 7 hari'),
                          ),
                          actionBtn(
                            'Abaikan',
                            AppColors.textSecondary,
                            () => _aksi(l, 'diabaikan',
                                'Mengabaikan laporan ${l.terlapor}'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (l.sudahDibalas)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Text(
                          'Sudah dibalas: ${l.balasan}',
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                    if (!l.sudahDibalas)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          actionBtn(
                            'Balas: Dieksekusi',
                            AppColors.success,
                            () => _balas(l, 'dieksekusi'),
                          ),
                          actionBtn(
                            'Balas: Ditolak',
                            AppColors.danger,
                            () => _balas(l, 'ditolak'),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

String _pesan(Object e) =>
    e is Exception ? e.toString().replaceFirst('Exception: ', '') : '$e';

/// Dialog balasan template untuk pelapor.
///
/// Mengembalikan `(template, alasan)` atau null bila dibatalkan.
Future<(String, String)?> _dialogBalasTemplate(
  BuildContext context,
  LaporanItem laporan, {
  required String template,
}) async {
  final alasan = TextEditingController();
  final hasil = await showAppDialog(
    context,
    title: template == 'ditolak'
        ? 'Tolak Laporan & Balas'
        : 'Konfirmasi Eksekusi & Balas',
    message: 'Balasan masuk ke chat pelapor "${laporan.pelapor}" sebagai '
        'ruang hanya-baca.',
    icon: template == 'ditolak'
        ? Icons.report_gmailerrorred_rounded
        : Icons.verified_rounded,
    iconColor: template == 'ditolak' ? AppColors.danger : AppColors.success,
    confirmLabel: 'Kirim Balasan',
    isDestructive: template == 'ditolak',
    content: _field(
      alasan,
      template == 'ditolak' ? 'Alasan penolakan' : 'Catatan admin (opsional)',
      maxLines: 3,
    ),
  );
  final teks = alasan.text.trim();
  alasan.dispose();
  if (hasil != true) return null;
  if (template == 'ditolak' && teks.isEmpty) return null;
  return (template, teks);
}

extension _CastAdminList on AdminList<Never> {
  AdminList<T> cast<T>() =>
      AdminList<T>(const [], tabelTersedia: tabelTersedia);
}

// ============================================================
// 2. MODERASI CHAT
// ============================================================

class ModerasiChatPage extends StatefulWidget {
  /// `true` bila ditampilkan di dalam tab shell admin (tanpa Scaffold/AppBar).
  final bool embedded;

  const ModerasiChatPage({super.key, this.embedded = false});

  @override
  State<ModerasiChatPage> createState() => _ModerasiChatPageState();
}

class _ModerasiChatPageState extends State<ModerasiChatPage> {
  final AdminService _service = AdminService();

  AdminList<LaporanItem> _list = AdminList.kosongBelumSiap.cast();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.fetchLaporan(tipe: 'chat');
      if (!mounted) return;
      setState(() => _list = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _aksi(LaporanItem laporan, String status, String log) async {
    final ok = await showAppDialog(
      context,
      title: switch (status) {
        'dihapus' => 'Hapus pesan ini?',
        'dibanned' => 'Blokir pengguna ini permanen?',
        _ => 'Abaikan laporan ini?',
      },
      message: '"${laporan.pesan}"',
      icon: Icons.forum_rounded,
      iconColor:
          status == 'diabaikan' ? AppColors.textSecondary : AppColors.danger,
      confirmLabel: 'Lanjutkan',
      isDestructive: status != 'diabaikan',
    );
    if (ok != true) return;
    try {
      await _service.ubahStatusLaporan(laporan.id, status);
      await _service.catatLog(log);
      if (!mounted) return;
      toast(context, 'Laporan chat diperbarui.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  Future<void> _balas(LaporanItem laporan, String template) async {
    final input =
        await _dialogBalasTemplate(context, laporan, template: template);
    if (input == null || !mounted) return;
    try {
      await _service.balasLaporan(
        laporan: laporan,
        template: input.$1,
        alasan: input.$2,
      );
      if (!mounted) return;
      toast(context, 'Balasan terkirim ke chat pelapor.',
          type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return adminPage(
      context: context,
      title: 'Moderasi Chat',
      subtitle: '${_list.data.length} pesan dilaporkan pengguna',
      embedded: widget.embedded,
      child: RefreshIndicator(
        onRefresh: _muat,
        child: adminAsync<LaporanItem>(
          loading: _loading,
          error: _error,
          tabelSiap: _list.tabelTersedia || _loading,
          data: _list.data,
          onRetry: _muat,
          emptyTitle: 'Tidak ada chat dilaporkan',
          emptyMessage: 'Belum ada pesan chat yang dilaporkan pengguna.',
          builder: (data) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: data.length,
            itemBuilder: (context, i) {
              final l = data[i];
              final selesai = l.status != 'baru';
              return itemCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.chat_bubble_outline_rounded,
                            size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${l.pelapor} → ${l.terlapor}',
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          l.waktu,
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                    Text(c['time']!, style: AppTextStyles.labelSmall.copyWith(color: AppColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('"${c['message']}"', style: AppTextStyles.bodySmall),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.flag, size: 12, color: AppColors.danger),
                    const SizedBox(width: 4),
                    Text(c['flag']!,
                        style: const TextStyle(color: AppColors.danger, fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    actionBtn('Hapus Pesan', AppColors.danger, () => toast(context, 'Pesan dihapus')),
                    const SizedBox(width: 8),
                    actionBtn('Banned Permanen', AppColors.tertiary, () => toast(context, 'Pengguna dibanned permanen')),
                    const SizedBox(width: 8),
                    actionBtn('Abaikan', AppColors.textSecondary, () => toast(context, 'Laporan diabaikan')),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.dangerSoft,
                        borderRadius: BorderRadius.circular(AppRadii.sm),
                      ),
                      child: Text(
                        l.pesan.isEmpty ? l.detail : '"${l.pesan}"',
                        style: AppTextStyles.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.flag_rounded,
                            size: 14, color: AppColors.danger),
                        const SizedBox(width: 4),
                        Text(
                          l.alasan,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        if (selesai)
                          AppStatusBadge(
                            label: l.status,
                            color: AppColors.textSecondary,
                            backgroundColor: AppColors.surfaceMuted,
                          ),
                      ],
                    ),
                    if (!selesai) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          actionBtn(
                            'Hapus Pesan',
                            AppColors.danger,
                            () => _aksi(l, 'dihapus',
                                'Menghapus pesan chat dari ${l.terlapor}'),
                          ),
                          actionBtn(
                            'Banned Permanen',
                            AppColors.tertiary,
                            () => _aksi(l, 'dibanned',
                                'Memblokir permanen ${l.terlapor}'),
                          ),
                          actionBtn(
                            'Abaikan',
                            AppColors.textSecondary,
                            () => _aksi(l, 'diabaikan',
                                'Mengabaikan laporan chat ${l.terlapor}'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (l.sudahDibalas)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                        ),
                        child: Text(
                          'Sudah dibalas: ${l.balasan}',
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                    if (!l.sudahDibalas)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          actionBtn(
                            'Balas: Dieksekusi',
                            AppColors.success,
                            () => _balas(l, 'dieksekusi'),
                          ),
                          actionBtn(
                            'Balas: Ditolak',
                            AppColors.danger,
                            () => _balas(l, 'ditolak'),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 3. MANAJEMEN PENGGUNA
// 3. REVIEW VIDEO & FOTO
// ============================================================

class ReviewVideoAIPage extends StatefulWidget {
  const ReviewVideoAIPage({super.key});

  @override
  State<ReviewVideoAIPage> createState() => _ReviewVideoAIPageState();
}

class _ReviewVideoAIPageState extends State<ReviewVideoAIPage> {
  final AdminService _service = AdminService();

  AdminList<MediaItem> _list = AdminList.kosongBelumSiap.cast();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.fetchMedia();
      if (!mounted) return;
      setState(() => _list = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _ubahStatus(MediaItem item, String status) async {
    try {
      await _service.ubahStatusMedia(item.id, status);
      await _service.catatLog(
        '${status == 'disetujui' ? 'Menyetujui' : 'Menolak'} kiriman ${item.namaUser}',
      );
      if (!mounted) return;
      toast(
        context,
        status == 'disetujui' ? 'Kiriman disetujui.' : 'Kiriman ditolak.',
        type:
            status == 'disetujui' ? AppSnackType.success : AppSnackType.warning,
      );
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return adminPage(
      context: context,
      title: 'Review Video & Foto',
      subtitle: '${_list.data.length} kiriman terdaftar',
      child: RefreshIndicator(
        onRefresh: _muat,
        child: adminAsync<MediaItem>(
          loading: _loading,
          error: _error,
          tabelSiap: _list.tabelTersedia || _loading,
          data: _list.data,
          onRetry: _muat,
          emptyTitle: 'Belum ada kiriman',
          emptyMessage: 'Tidak ada video atau foto yang menunggu tinjauan.',
          builder: (data) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: data.length,
            itemBuilder: (context, i) {
              final m = data[i];
              final menunggu = m.status == 'menunggu';
              return itemCard(
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.textPrimary,
                        borderRadius: BorderRadius.circular(AppRadii.sm),
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Icon(
                              m.isVideo
                                  ? Icons.videocam_rounded
                                  : Icons.image_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: m.isVideo
                                    ? AppColors.secondary
                                    : AppColors.primary,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(8),
                                  bottomRight: Radius.circular(AppRadii.sm),
                                ),
                              ),
                              child: Text(
                                m.isVideo ? 'VIDEO' : 'FOTO',
                                style: AppTextStyles.labelXSmall.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.deskripsi.isEmpty
                                ? 'Kiriman pengguna'
                                : m.deskripsi,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${m.namaUser} • ${m.waktu}',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 6),
                          AppStatusBadge(
                            label: m.status,
                            color: menunggu
                                ? AppColors.tertiary
                                : (m.status == 'disetujui'
                                    ? AppColors.success
                                    : AppColors.danger),
                          ),
                        ],
                      ),
                    ),
                    if (menunggu) ...[
                      const SizedBox(width: 8),
                      Column(
                        children: [
                          actionBtn('Setujui', AppColors.success,
                              () => _ubahStatus(m, 'disetujui')),
                          const SizedBox(height: 6),
                          actionBtn('Tolak', AppColors.danger,
                              () => _ubahStatus(m, 'ditolak')),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 4. MANAJEMEN PENGGUNA
// ============================================================

class ManajemenPenggunaPage extends StatefulWidget {
  const ManajemenPenggunaPage({super.key});

  @override
  State<ManajemenPenggunaPage> createState() => _ManajemenPenggunaPageState();
}

class _ManajemenPenggunaPageState extends State<ManajemenPenggunaPage> {
  final AdminService _service = AdminService();

  List<PenggunaItem> _pengguna = const [];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.fetchPengguna();
      if (!mounted) return;
      setState(() => _pengguna = data);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setBanned(PenggunaItem user) async {
    final ok = await showAppDialog(
      context,
      title: user.banned ? 'Buka blokir pengguna?' : 'Blokir pengguna ini?',
      message:
          '${user.nama} akan ${user.banned ? 'kembali bisa' : 'tidak bisa'} '
          'mengakses aplikasi.',
      icon: Icons.block_rounded,
      confirmLabel: user.banned ? 'Buka blokir' : 'Blokir',
      isDestructive: !user.banned,
    );
    if (ok != true) return;
    try {
      await _service.setBanned(user.id, !user.banned);
      await _service.catatLog(
        '${user.banned ? 'Membuka blokir' : 'Memblokir'} ${user.nama}',
      );
      if (!mounted) return;
      toast(
        context,
        user.banned ? 'Blokir dibuka.' : 'Pengguna diblokir.',
        type: AppSnackType.success,
      );
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _pengguna.where((u) {
      final q = _query.toLowerCase();
      return u.nama.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q);
    }).toList();

    return adminPage(
      context: context,
      title: 'Manajemen Pengguna',
      subtitle: '${_pengguna.length} pengguna terdaftar',
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari nama atau username...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                filled: true,
                fillColor: AppColors.fieldFill,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _muat,
              child: adminAsync<PenggunaItem>(
                loading: _loading,
                error: _error,
                tabelSiap: true,
                data: filtered,
                onRetry: _muat,
                emptyTitle: 'Pengguna tidak ditemukan',
                emptyMessage: 'Tidak ada pengguna yang cocok dengan pencarian.',
                builder: (data) => ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: data.length,
                  itemBuilder: (context, i) {
                    final u = data[i];
                    return itemCard(
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: u.banned
                                ? AppColors.surfaceMuted
                                : AppColors.purpleSoft,
                            child: Text(
                              u.nama.isEmpty ? '?' : u.nama[0].toUpperCase(),
                              style: TextStyle(
                                color: u.banned
                                    ? AppColors.textMuted
                                    : AppColors.secondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.nama,
                                  style: AppTextStyles.labelMedium.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${u.roleLabel} • Streak ${u.streak} hari'
                                  '${u.banned ? ' • Diblokir' : ''}',
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: u.banned
                                        ? AppColors.danger
                                        : AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          actionBtn(
                            u.banned ? 'Buka Banned' : 'Banned',
                            u.banned ? AppColors.success : AppColors.danger,
                            () => _setBanned(u),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 4. LEADERBOARD & POIN
// ============================================================

class LeaderboardPoinPage extends StatefulWidget {
  const LeaderboardPoinPage({super.key});

  @override
  State<LeaderboardPoinPage> createState() => _LeaderboardPoinPageState();
}

class _LeaderboardPoinPageState extends State<LeaderboardPoinPage> {
  final AdminService _service = AdminService();

  List<PenggunaItem> _pengguna = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.fetchPengguna();
      if (!mounted) return;
      setState(() {
        _pengguna = data.toList()..sort((a, b) => b.points.compareTo(a.points));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset(PenggunaItem user) async {
    final ok = await showAppDialog(
      context,
      title: 'Reset poin pengguna?',
      message: 'Poin dan XP ${user.nama} akan dikembalikan ke 0.',
      icon: Icons.restart_alt_rounded,
      confirmLabel: 'Reset',
      isDestructive: true,
    );
    if (ok != true) return;
    try {
      await _service.resetPoin(user.id);
      await _service.catatLog('Mereset poin ${user.nama}');
      if (!mounted) return;
      toast(context, 'Poin direset.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return adminPage(
      context: context,
      title: 'Leaderboard & Poin',
      subtitle: 'Peringkat berdasarkan poin terbanyak',
      child: RefreshIndicator(
        onRefresh: _muat,
        child: adminAsync<PenggunaItem>(
          loading: _loading,
          error: _error,
          tabelSiap: true,
          data: _pengguna,
          onRetry: _muat,
          emptyTitle: 'Belum ada peringkat',
          emptyMessage: 'Belum ada pengguna dengan poin.',
          builder: (data) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: data.length,
            itemBuilder: (context, i) {
              final u = data[i];
              final rank = i + 1;
              final medal = rank == 1
                  ? Colors.amber
                  : (rank == 2
                      ? Colors.grey
                      : (rank == 3 ? Colors.brown : AppColors.surfaceMuted));
              return itemCard(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: medal,
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: rank <= 3
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            u.nama,
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${u.points} poin • ${u.xp} XP',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    actionBtn(
                        'Reset Poin', AppColors.tertiary, () => _reset(u)),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 5. MANAGEMENT MATERI (TERSAMBUNG KE SUPABASE)
//    Tingkat 1: Materi (cth. Abjad BISINDO A-Z)
//    Tombol "Isi" -> BabMateriPage
// ============================================================

class ManagementMateriPage extends StatefulWidget {
  const ManagementMateriPage({super.key});

  @override
  State<ManagementMateriPage> createState() => _ManagementMateriPageState();
}

class _ManagementMateriPageState extends State<ManagementMateriPage> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _materi = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
  /// `true` bila ditampilkan di dalam tab shell admin (tanpa AppBar).
  final bool embedded;

  const ManagementMateriPage({super.key, this.embedded = false});

  @override
  State<ManagementMateriPage> createState() => _ManagementMateriPageState();
}

class _ManagementMateriPageState extends State<ManagementMateriPage> {
  final AdminService _service = AdminService();

  List<MateriAdminItem> _materi = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.fetchMateriAdmin();
      if (!mounted) return;
      setState(() => _materi = data);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _bukaWizard() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WizardMateriPage(urutanAwal: _materi.length + 1),
      ),
    ).then((_) {
      if (mounted) _muat();
    });
  }

  void _bukaEdit(MateriAdminItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditMateriAdminPage(materi: item)),
    ).then((_) {
      if (mounted) _muat();
    });
  }

  Future<void> _hapus(MateriAdminItem item) async {
    final ok = await showAppDialog(
      context,
      title: 'Hapus materi?',
      message: '"${item.judul}" beserta kuis terkait akan dihapus.',
      icon: Icons.delete_outline_rounded,
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (ok != true) return;
    try {
      await _service.hapusMateri(item.id);
      await _service.catatLog('Menghapus materi "${item.judul}"');
      if (!mounted) return;
      toast(context, 'Materi dihapus.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fab = AppFab(
      label: 'Materi',
      onPressed: _bukaWizard,
    );
    final isi = RefreshIndicator(
      onRefresh: _muat,
      child: adminAsync<MateriAdminItem>(
        loading: _loading,
        error: _error,
        tabelSiap: true,
        data: _materi,
        onRetry: _muat,
        emptyTitle: 'Belum ada materi',
        emptyMessage: 'Tambahkan materi pertama lewat tombol di bawah.',
        builder: (data) => ListView.builder(
          padding: EdgeInsets.only(
            bottom: widget.embedded
                ? AppBottomNavBar.reservedSpace(context) + 16
                : 100,
            top: 4,
          ),
          itemCount: data.length,
          itemBuilder: (context, i) {
            final m = data[i];
            return itemCard(
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.pinkSoft,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: const Icon(Icons.menu_book_rounded,
                        color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${m.urutan}. ${m.judul}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${m.jumlahKuis} kuis • '
                          '${m.published ? 'Terbit' : 'Draf'}',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.textMuted),
                        ),
                        if (m.adaGambar || m.adaVideo || m.adaKamera)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (m.adaGambar)
                                  const AppStatusBadge(
                                    label: 'Foto',
                                    color: AppColors.secondary,
                                    backgroundColor: AppColors.purpleSoft,
                                  ),
                                if (m.adaVideo)
                                  const AppStatusBadge(
                                    label: 'Video',
                                    color: AppColors.info,
                                    backgroundColor: AppColors.infoSoft,
                                  ),
                                if (m.adaKamera)
                                  AppStatusBadge(
                                    label: 'Kamera ${m.kameraHuruf}',
                                    color: AppColors.tertiary,
                                    backgroundColor: AppColors.orangeSoft,
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  actionBtn(
                    'Edit',
                    AppColors.primary,
                    () => _bukaEdit(m),
                  ),
                  const SizedBox(width: 6),
                  actionBtn('Hapus', AppColors.danger, () => _hapus(m)),
                ],
              ),
            );
          },
        ),
      ),
    );

    if (widget.embedded) {
      // Shell admin memakai `extendBody` dan halaman ini tidak punya
      // `bottomNavigationBar` sendiri, jadi FAB perlu digeser manual agar
      // melayang sedikit di atas navbar.
      return Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: Padding(
          padding: EdgeInsets.only(
            bottom: AppBottomNavBar.barTopOffset(context) + 28,
          ),
          child: fab,
        ),
        body: isi,
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text('Management Materi', style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: fab,
      body: isi,
    );
  }
}

// ============================================================
// 7. MANAGEMENT KUIS
// ============================================================

class ManagementKuisPage extends StatefulWidget {
  /// `true` bila ditampilkan di dalam tab shell admin (tanpa AppBar).
  final bool embedded;

  const ManagementKuisPage({super.key, this.embedded = false});

  @override
  State<ManagementKuisPage> createState() => _ManagementKuisPageState();
}

class _ManagementKuisPageState extends State<ManagementKuisPage> {
  final AdminService _service = AdminService();

  List<KuisAdminItem> _kuis = const [];
  List<KuisAdminItem> _latihan = const [];
  List<MateriAdminItem> _materi = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _db.from('materi').select().order('urutan', ascending: true);
      if (!mounted) return;
      setState(() {
        _materi = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat materi.';
        _loading = false;
      });
    }
  }

  Future<void> _showForm({Map<String, dynamic>? existing}) async {
    final judul = TextEditingController(text: existing?['judul'] ?? '');
    final deskripsi = TextEditingController(text: existing?['deskripsi'] ?? '');
    final urutan = TextEditingController(
      text: '${existing?['urutan'] ?? _materi.length + 1}',
    );
    bool terbit = existing?['is_published'] ?? true;
    String? err;
    bool saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? 'Tambah Materi' : 'Edit Materi',
                      style: AppTextStyles.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: judul,
                      decoration: const InputDecoration(labelText: 'Judul materi'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: deskripsi,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: urutan,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Urutan'),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tampilkan ke pengguna'),
                      value: terbit,
                      onChanged: (v) => setModal(() => terbit = v),
                    ),
                    if (err != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(err!, style: const TextStyle(color: AppColors.danger)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: saving
                            ? null
                            : () async {
                                final j = judul.text.trim();
                                final u = int.tryParse(urutan.text.trim());
                                if (j.isEmpty) {
                                  setModal(() => err = 'Judul wajib diisi');
                                  return;
                                }
                                if (u == null) {
                                  setModal(() => err = 'Urutan harus berupa angka');
                                  return;
                                }
                                setModal(() {
                                  saving = true;
                                  err = null;
                                });
                                final d = deskripsi.text.trim();
                                final payload = {
                                  'judul': j,
                                  'deskripsi': d.isEmpty ? null : d,
                                  'urutan': u,
                                  'is_published': terbit,
                                };
                                try {
                                  if (existing == null) {
                                    await _db.from('materi').insert(payload);
                                  } else {
                                    final res = await _db
                                        .from('materi')
                                        .update(payload)
                                        .eq('id', existing['id'])
                                        .select();
                                    if (res.isEmpty) throw Exception('ditolak');
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx, true);
                                } catch (e) {
                                  if (!ctx.mounted) return;
                                  setModal(() {
                                    saving = false;
                                    err = 'Gagal menyimpan. Cek izin admin (RLS) di Supabase.';
                                  });
                                }
                              },
                        child: Text(
                          saving ? 'Menyimpan...' : 'Simpan',
                          style: const TextStyle(
                            color: AppColors.textOnPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      if (!mounted) return;
      toast(context, existing == null ? 'Materi ditambahkan' : 'Materi diperbarui');
      _load();
    }
  }

  Future<void> _hapus(Map<String, dynamic> m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus materi?'),
        content: Text('"${m['judul']}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await _db.from('materi').delete().eq('id', m['id']).select();
      if (res.isEmpty) throw Exception('ditolak');
      if (!mounted) return;
      toast(context, '"${m['judul']}" dihapus');
      _load();
    } on PostgrestException catch (e) {
      if (!mounted) return;
      toast(
        context,
        e.code == '23503'
            ? 'Tidak bisa dihapus: masih ada kuis atau isi materi yang terkait.'
            : 'Gagal menghapus: ${e.message}',
      );
    } catch (_) {
      if (!mounted) return;
      toast(context, 'Gagal menghapus. Cek izin admin di Supabase.');
    }
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (_materi.isEmpty) {
      return const Center(child: Text('Belum ada materi. Tekan "Tambah Materi".'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: _materi.length,
        itemBuilder: (context, i) {
          final m = _materi[i];
          final terbit = m['is_published'] == true;
          return itemCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.pinkSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.menu_book, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m['judul'] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Urutan ${m['urutan']} • ${terbit ? 'Terbit' : 'Draft'}',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: terbit ? AppColors.success : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
      final kuis = await _service.fetchKuisAdmin();
      final latihan = await _service.fetchLatihanAdmin();
      final materi = await _service.fetchMateriAdmin();
      if (!mounted) return;
      setState(() {
        _kuis = kuis.where((k) => !k.isLatihan).toList();
        _latihan = latihan;
        _materi = materi;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _bukaSoal(KuisAdminItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SoalKuisAdminPage(kuis: item)),
    ).then((_) {
      if (mounted) _muat();
    });
  }

  void _bukaEditKuis(KuisAdminItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditKuisAdminPage(kuis: item)),
    ).then((_) {
      if (mounted) _muat();
    });
  }

  Future<void> _formLatihan(KuisAdminItem? existing) async {
    final judul = TextEditingController(text: existing?.judul ?? '');
    final xp = TextEditingController(text: '${existing?.xpReward ?? 10}');
    final simpan = await showAppDialog(
      context,
      title: existing == null ? 'Tambah Latihan Soal' : 'Edit Latihan Soal',
      message: 'Latihan soal mandiri tidak terikat satu materi.',
      icon: Icons.quiz_rounded,
      confirmLabel: 'Simpan',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field(judul, 'Judul latihan'),
          const SizedBox(height: 10),
          _field(xp, 'XP reward', keyboard: TextInputType.number),
        ],
      ),
    );
    final judulTeks = judul.text.trim();
    final xpAngka = int.tryParse(xp.text.trim()) ?? (existing?.xpReward ?? 10);
    judul.dispose();
    xp.dispose();

    if (simpan != true) return;
    if (judulTeks.isEmpty) {
      if (!mounted) return;
      toast(context, 'Judul latihan wajib diisi.', type: AppSnackType.warning);
      return;
    }
    try {
      await _service.simpanLatihan(
        id: existing?.id,
        judul: judulTeks,
        xpReward: xpAngka,
      );
      await _service.catatLog(
        '${existing == null ? 'Menambah' : 'Mengedit'} latihan soal '
        '"$judulTeks"',
      );
      if (!mounted) return;
      toast(
        context,
        existing == null ? 'Latihan ditambahkan.' : 'Latihan diperbarui.',
        type: AppSnackType.success,
      );
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  void _bukaWizard() {
    if (_materi.isEmpty) {
      toast(context, 'Tambahkan materi terlebih dahulu.',
          type: AppSnackType.warning);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WizardKuisPage(materi: _materi)),
    ).then((_) {
      if (mounted) _muat();
    });
  }

  Future<void> _hapus(KuisAdminItem item) async {
    final ok = await showAppDialog(
      context,
      title: 'Hapus kuis?',
      message: '"${item.judul}" beserta soal terkait akan dihapus.',
      icon: Icons.delete_outline_rounded,
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (ok != true) return;
    try {
      await _service.hapusKuis(item.id);
      await _service.catatLog('Menghapus kuis "${item.judul}"');
      if (!mounted) return;
      toast(context, 'Kuis dihapus.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  Widget _kartuKuis(KuisAdminItem k) {
    final materiJudul = k.isLatihan
        ? 'Latihan soal mandiri'
        : (_materi
                .where((m) => m.id == k.materiId)
                .map((m) => m.judul)
                .firstOrNull ??
            'Tanpa materi');
    return itemCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.purpleSoft,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: Icon(
                  k.isLatihan ? Icons.quiz_rounded : Icons.assignment_rounded,
                  color: AppColors.secondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      k.judul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$materiJudul • ${k.jumlahSoal}/$maksSoalPerKuis soal • '
                      '+${k.xpReward} XP',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall
                          .copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              actionBtn(
                'Soal (${k.jumlahSoal})',
                AppColors.secondary,
                () => _bukaSoal(k),
              ),
              actionBtn(
                'Edit',
                AppColors.primary,
                () => k.isLatihan ? _formLatihan(k) : _bukaEditKuis(k),
              ),
              actionBtn('Hapus', AppColors.danger, () => _hapus(k)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fab = AppFab(
      label: 'Kuis',
      onPressed: _bukaWizard,
    );
    final isi = RefreshIndicator(
      onRefresh: _muat,
      child: adminAsync<KuisAdminItem>(
        loading: _loading,
        error: _error,
        tabelSiap: true,
        data: [..._kuis, ..._latihan],
        onRetry: _muat,
        emptyTitle: 'Belum ada kuis',
        emptyMessage: 'Tambahkan kuis pertama lewat tombol di bawah.',
        builder: (_) => ListView(
          padding: EdgeInsets.only(
            bottom: widget.embedded
                ? AppBottomNavBar.reservedSpace(context) + 16
                : 100,
            top: 4,
          ),
          children: [
            _judulSeksi(
              'Kuis Materi',
              '${_kuis.length} kuis, maksimal $maksSoalPerKuis soal',
            ),
            if (_kuis.isEmpty)
              _seksiKosong('Belum ada kuis materi.')
            else
              ..._kuis.map(_kartuKuis),
            const SizedBox(height: 20),
            _judulSeksi(
              'Latihan Soal Mandiri',
              '${_latihan.length} latihan, tidak terikat materi',
              trailing: actionBtn(
                'Tambah Latihan',
                AppColors.secondary,
                () => _formLatihan(null),
              ),
            ),
            if (_latihan.isEmpty)
              _seksiKosong('Belum ada latihan soal mandiri.')
            else
              ..._latihan.map(_kartuKuis),
          ],
        ),
      ),
    );

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: Padding(
          padding: EdgeInsets.only(
            bottom: AppBottomNavBar.barTopOffset(context) + 28,
          ),
          child: fab,
        ),
        body: isi,
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text('Management Kuis', style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: fab,
      body: isi,
    );
  }

  Widget _judulSeksi(String judul, String subtitle, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(judul, style: AppTextStyles.titleMedium),
                Text(
                  subtitle,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: AppColors.textMuted),
                ),
                actionBtn('Isi', AppColors.secondary, () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BabMateriPage(materi: m)),
                  );
                }),
                const SizedBox(width: 6),
                actionBtn('Edit', AppColors.primary, () => _showForm(existing: m)),
                const SizedBox(width: 6),
                actionBtn('Hapus', AppColors.danger, () => _hapus(m)),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _seksiKosong(String pesan) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Text(
        pesan,
        style: AppTextStyles.bodySmall.copyWith(color: AppColors.textMuted),
      ),
    );
  }
}

// ============================================================
// 7b. KELOLA SOAL KUIS
// ============================================================

/// Kelola soal satu kuis/latihan: teks atau bergambar, maksimal 20 soal.
class SoalKuisAdminPage extends StatefulWidget {
  final KuisAdminItem kuis;

  const SoalKuisAdminPage({super.key, required this.kuis});

  @override
  State<SoalKuisAdminPage> createState() => _SoalKuisAdminPageState();
}

class _SoalKuisAdminPageState extends State<SoalKuisAdminPage> {
  final AdminService _service = AdminService();

  List<SoalAdminItem> _soal = const [];
  bool _loading = true;
  String? _error;

  bool get _penuh => _soal.length >= maksSoalPerKuis;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.fetchSoalAdmin(widget.kuis.id);
      if (!mounted) return;
      setState(() => _soal = data);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _form(SoalAdminItem? existing) {
    if (existing == null && _penuh) {
      toast(
        context,
        'Batas $maksSoalPerKuis soal sudah tercapai. Hapus soal lain dulu.',
        type: AppSnackType.warning,
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditSoalKuisPage(
          kuisId: widget.kuis.id,
          judulKuis: widget.kuis.judul,
          nomorAwal: _soal.length + 1,
          soal: existing,
        ),
      ),
    ).then((_) {
      if (mounted) _muat();
    });
  }

  Future<void> _hapus(SoalAdminItem item) async {
    final ok = await showAppDialog(
      context,
      title: 'Hapus soal ini?',
      message: 'Soal akan hilang dari kuis "${widget.kuis.judul}".',
      icon: Icons.delete_outline_rounded,
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (ok != true) return;
    try {
      await _service.hapusSoal(item.id);
      await _service.catatLog('Menghapus soal "${widget.kuis.judul}"');
      if (!mounted) return;
      toast(context, 'Soal dihapus.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  Widget _gambar(String url, {double height = 120}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.sm),
      child: Image.network(
        url,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: height,
          alignment: Alignment.center,
          color: AppColors.surfaceMuted,
          child: const Icon(Icons.broken_image_rounded,
              color: AppColors.textMuted),
        ),
      ),
    );
  }

  Widget _kartuSoal(SoalAdminItem s, int index) {
    return itemCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Soal ${index + 1}',
                style: AppTextStyles.labelMedium
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              if (s.adaGambar)
                const AppStatusBadge(
                  label: 'Bergambar',
                  color: AppColors.secondary,
                  backgroundColor: AppColors.purpleSoft,
                ),
              const Spacer(),
              actionBtn('Edit', AppColors.primary, () => _form(s)),
              const SizedBox(width: 6),
              actionBtn('Hapus', AppColors.danger, () => _hapus(s)),
            ],
          ),
          const SizedBox(height: 8),
          if (s.pertanyaan.isNotEmpty)
            Text(s.pertanyaan,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                )),
          if (s.gambarPertanyaan != null) ...[
            const SizedBox(height: 8),
            _gambar(s.gambarPertanyaan!),
          ],
          const SizedBox(height: 8),
          for (var i = 0; i < s.opsi.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    String.fromCharCode(65 + i) == s.jawabanBenar
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: String.fromCharCode(65 + i) == s.jawabanBenar
                        ? AppColors.success
                        : AppColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${String.fromCharCode(65 + i)}. ${s.opsi[i]}',
                          style: AppTextStyles.bodySmall,
                        ),
                        if (i < s.opsiGambar.length &&
                            s.opsiGambar[i].trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          _gambar(s.opsiGambar[i], height: 70),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (s.penjelasan.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Text('Penjelasan: ${s.penjelasan}',
                  style: AppTextStyles.bodySmall),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text('Management Materi', style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () => _showForm(),
        icon: const Icon(Icons.add, color: AppColors.textOnPrimary),
        label: const Text('Tambah Materi', style: TextStyle(color: AppColors.textOnPrimary)),
      ),
      body: _buildBody(),
    );
  }
}

// ============================================================
// BAB MATERI (tabel bab_materi)
//    Tingkat 2: Bab di dalam materi (cth. A-E, F-J, K-O ...)
//    Tombol "Isi" -> IsiMateriPage
// ============================================================

class BabMateriPage extends StatefulWidget {
  const BabMateriPage({super.key, required this.materi});

  final Map<String, dynamic> materi;

  @override
  State<BabMateriPage> createState() => _BabMateriPageState();
}

class _BabMateriPageState extends State<BabMateriPage> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _bab = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _db
          .from('bab_materi')
          .select()
          .eq('materi_id', widget.materi['id'])
          .order('urutan', ascending: true);
      if (!mounted) return;
      setState(() {
        _bab = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      debugPrint('Gagal memuat bab: $e');
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat bab. Pastikan tabel bab_materi sudah dibuat.';
        _loading = false;
      });
    }
  }

  Future<void> _showForm({Map<String, dynamic>? existing}) async {
    final judul = TextEditingController(text: existing?['judul'] ?? '');
    final deskripsi = TextEditingController(text: existing?['deskripsi'] ?? '');
    final berikutnya = _bab.isEmpty ? 1 : ((_bab.last['urutan'] as num).toInt() + 1);
    final urutan = TextEditingController(text: '${existing?['urutan'] ?? berikutnya}');
    String? err;
    bool saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            Future<void> simpan() async {
              final j = judul.text.trim();
              final u = int.tryParse(urutan.text.trim());
              if (j.isEmpty) {
                setModal(() => err = 'Nama bab wajib diisi');
                return;
              }
              if (u == null) {
                setModal(() => err = 'Urutan harus berupa angka');
                return;
              }
              setModal(() {
                saving = true;
                err = null;
              });
              final d = deskripsi.text.trim();
              final payload = {
                'materi_id': widget.materi['id'],
                'judul': j,
                'deskripsi': d.isEmpty ? null : d,
                'urutan': u,
              };
              try {
                if (existing == null) {
                  await _db.from('bab_materi').insert(payload);
                } else {
                  final res = await _db
                      .from('bab_materi')
                      .update(payload)
                      .eq('id', existing['id'])
                      .select();
                  if (res.isEmpty) throw Exception('ditolak');
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                debugPrint('Gagal menyimpan bab: $e');
                if (!ctx.mounted) return;
                setModal(() {
                  saving = false;
                  err = 'Gagal menyimpan. Cek tabel dan izin admin (RLS) di Supabase.';
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(existing == null ? 'Tambah Bab' : 'Edit Bab',
                        style: AppTextStyles.titleLarge),
                    const SizedBox(height: 16),
                    TextField(
                      controller: judul,
                      decoration: const InputDecoration(labelText: 'Nama bab, cth. A-E'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: deskripsi,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: urutan,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Urutan'),
                    ),
                    const SizedBox(height: 12),
                    if (err != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(err!, style: const TextStyle(color: AppColors.danger)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: saving ? null : simpan,
                        child: Text(
                          saving ? 'Menyimpan...' : 'Simpan',
                          style: const TextStyle(
                            color: AppColors.textOnPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      toast(context, existing == null ? 'Bab ditambahkan' : 'Bab diperbarui');
      _load();
    }
  }

  Future<void> _hapus(Map<String, dynamic> b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus bab?'),
        content: Text(
            'Bab "${b['judul']}" beserta SEMUA isinya (huruf, gambar, penjelasan) akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await _db.from('bab_materi').delete().eq('id', b['id']).select();
      if (res.isEmpty) throw Exception('ditolak');
      if (!mounted) return;
      toast(context, 'Bab "${b['judul']}" dihapus');
      _load();
    } catch (e) {
      debugPrint('Gagal menghapus bab: $e');
      if (!mounted) return;
      toast(context, 'Gagal menghapus. Cek izin admin di Supabase.');
    }
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              TextButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    if (_bab.isEmpty) {
      return const Center(child: Text('Belum ada bab. Tekan "Tambah Bab".'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: _bab.length,
        itemBuilder: (context, i) {
          final b = _bab[i];
          final desk = (b['deskripsi'] ?? '').toString();
          return itemCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.purpleSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.folder_outlined, color: AppColors.secondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${b['judul'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        desk.isEmpty ? 'Urutan ${b['urutan']}' : 'Urutan ${b['urutan']} • $desk',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSmall.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                actionBtn('Isi', AppColors.secondary, () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => IsiMateriPage(materi: widget.materi, bab: b),
                    ),
                  );
                }),
                const SizedBox(width: 6),
                actionBtn('Edit', AppColors.primary, () => _showForm(existing: b)),
                const SizedBox(width: 6),
                actionBtn('Hapus', AppColors.danger, () => _hapus(b)),
        title: Text('Soal Kuis', style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: AppFab(
        label: _penuh ? 'Batas $maksSoalPerKuis soal' : 'Soal',
        icon: _penuh ? Icons.block_rounded : Icons.add_rounded,
        muted: _penuh,
        onPressed: () => _form(null),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.kuis.judul, style: AppTextStyles.titleMedium),
                const SizedBox(height: 2),
                Text(
                  '${_soal.length} dari $maksSoalPerKuis soal • '
                  '+${widget.kuis.xpReward} XP',
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _muat,
              child: adminAsync<SoalAdminItem>(
                loading: _loading,
                error: _error,
                tabelSiap: true,
                data: _soal,
                onRetry: _muat,
                emptyTitle: 'Belum ada soal',
                emptyMessage: 'Tambahkan soal pertama lewat tombol di bawah. '
                    'Soal bisa berupa teks, gambar, atau keduanya.',
                builder: (data) => ListView.builder(
                  padding: const EdgeInsets.only(bottom: 100, top: 4),
                  itemCount: data.length,
                  itemBuilder: (context, i) => _kartuSoal(data[i], i),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text(widget.materi['judul'] ?? 'Bab Materi',
            style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: _loading ? null : () => _showForm(),
        icon: const Icon(Icons.add, color: AppColors.textOnPrimary),
        label: const Text('Tambah Bab', style: TextStyle(color: AppColors.textOnPrimary)),
      ),
      body: _buildBody(),
    );
  }
}

// ============================================================
// ISI MATERI (tabel isi_materi)
//    Tingkat 3: Huruf/gerakan di dalam sebuah bab
//    (judul, gambar, penjelasan)
// ============================================================

class IsiMateriPage extends StatefulWidget {
  const IsiMateriPage({super.key, required this.materi, required this.bab});

  final Map<String, dynamic> materi;
  final Map<String, dynamic> bab;

  @override
  State<IsiMateriPage> createState() => _IsiMateriPageState();
}

class _IsiMateriPageState extends State<IsiMateriPage> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _isi = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _db
          .from('isi_materi')
          .select()
          .eq('bab_id', widget.bab['id'])
          .order('urutan', ascending: true);
      if (!mounted) return;
      setState(() {
        _isi = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      debugPrint('Gagal memuat isi materi: $e');
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat isi materi. Pastikan kolom bab_id sudah ditambahkan.';
        _loading = false;
      });
    }
  }

  Future<void> _showForm({Map<String, dynamic>? existing}) async {
    // Urutan baru = urutan terbesar di bab ini + 1
    final berikutnya =
        _isi.isEmpty ? 1 : ((_isi.last['urutan'] as num).toInt() + 1);
    final judul = TextEditingController(text: existing?['judul'] ?? '');
    final deskripsi = TextEditingController(text: existing?['deskripsi'] ?? '');
    final gambar = TextEditingController(text: existing?['gambar_url'] ?? '');
    final urutan = TextEditingController(text: '${existing?['urutan'] ?? berikutnya}');
    String? err;
    bool saving = false;
    bool uploading = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            // Pilih file, upload ke Storage, lalu isi link otomatis
            Future<void> pilihGambar() async {
              setModal(() {
                uploading = true;
                err = null;
              });
              try {
                final file = await ImagePicker()
                    .pickImage(source: ImageSource.gallery);
                if (file == null) {
                  if (ctx.mounted) setModal(() => uploading = false);
                  return;
                }
                const tipe = {
                  'jpg': 'image/jpeg',
                  'jpeg': 'image/jpeg',
                  'png': 'image/png',
                  'gif': 'image/gif',
                  'webp': 'image/webp',
                };
                final ext = file.name.split('.').last.toLowerCase();
                final bytes = await file.readAsBytes();
                String? pesan;
                if (!tipe.containsKey(ext)) {
                  pesan = 'Format harus JPG, PNG, GIF, atau WEBP';
                } else if (bytes.length > 5 * 1024 * 1024) {
                  pesan = 'Ukuran gambar maksimal 5 MB';
                }
                if (pesan != null) {
                  if (ctx.mounted) {
                    setModal(() {
                      uploading = false;
                      err = pesan;
                    });
                  }
                  return;
                }
                final path = 'isi/${DateTime.now().microsecondsSinceEpoch}.$ext';
                final bucket = _db.storage.from('materi');
                await bucket.uploadBinary(
                  path,
                  bytes,
                  fileOptions: FileOptions(contentType: tipe[ext]),
                );
                if (!ctx.mounted) return;
                setModal(() {
                  gambar.text = bucket.getPublicUrl(path);
                  uploading = false;
                });
              } catch (e) {
                debugPrint('Gagal upload gambar: $e');
                if (!ctx.mounted) return;
                setModal(() {
                  uploading = false;
                  err = 'Gagal upload. Cek bucket dan izin Storage di Supabase.';
                });
              }
            }

            Future<void> simpan() async {
              final j = judul.text.trim();
              final u = int.tryParse(urutan.text.trim());
              if (j.isEmpty) {
                setModal(() => err = 'Judul wajib diisi');
                return;
              }
              if (u == null) {
                setModal(() => err = 'Urutan harus berupa angka');
                return;
              }
              setModal(() {
                saving = true;
                err = null;
              });
              final d = deskripsi.text.trim();
              final g = gambar.text.trim();
              final payload = {
                'materi_id': widget.materi['id'],
                'bab_id': widget.bab['id'],
                'judul': j,
                'deskripsi': d.isEmpty ? null : d,
                'gambar_url': g.isEmpty ? null : g,
                'urutan': u,
              };
              try {
                if (existing == null) {
                  await _db.from('isi_materi').insert(payload);
                } else {
                  final res = await _db
                      .from('isi_materi')
                      .update(payload)
                      .eq('id', existing['id'])
                      .select();
                  if (res.isEmpty) throw Exception('ditolak');
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                debugPrint('Gagal menyimpan isi materi: $e');
                if (!ctx.mounted) return;
                setModal(() {
                  saving = false;
                  err = 'Gagal menyimpan. Cek izin admin (RLS) di Supabase.';
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(existing == null ? 'Tambah Isi' : 'Edit Isi',
                        style: AppTextStyles.titleLarge),
                    const SizedBox(height: 16),
                    TextField(
                      controller: judul,
                      decoration: const InputDecoration(labelText: 'Judul, cth. Huruf A'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: deskripsi,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Penjelasan gerakan (opsional)'),
                    ),
                    const SizedBox(height: 12),
                    if (gambar.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Image.network(
                          gambar.text,
                          height: 120,
                          errorBuilder: (context, error, stackTrace) =>
                              const Text('Gambar tidak bisa ditampilkan'),
                        ),
                      ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: uploading || saving ? null : pilihGambar,
                          icon: const Icon(Icons.upload),
                          label: Text(uploading ? 'Mengupload...' : 'Pilih Gambar'),
                        ),
                        if (gambar.text.isNotEmpty)
                          TextButton(
                            onPressed: uploading || saving
                                ? null
                                : () => setModal(() => gambar.clear()),
                            child: const Text('Hapus gambar'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: urutan,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Urutan'),
                    ),
                    const SizedBox(height: 12),
                    if (err != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(err!, style: const TextStyle(color: AppColors.danger)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: saving || uploading ? null : simpan,
                        child: Text(
                          saving ? 'Menyimpan...' : 'Simpan',
                          style: const TextStyle(
                            color: AppColors.textOnPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      toast(context, existing == null ? 'Isi ditambahkan' : 'Isi diperbarui');
      _load();
    }
  }

  Future<void> _hapus(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus isi materi?'),
        content: Text('"${item['judul'] ?? ''}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await _db.from('isi_materi').delete().eq('id', item['id']).select();
      if (res.isEmpty) throw Exception('ditolak');
      if (!mounted) return;
      toast(context, 'Isi dihapus');
      _load();
    } catch (e) {
      debugPrint('Gagal menghapus isi materi: $e');
      if (!mounted) return;
      toast(context, 'Gagal menghapus. Cek izin admin di Supabase.');
    }
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              TextButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    if (_isi.isEmpty) {
      return const Center(child: Text('Belum ada isi. Tekan "Tambah Isi".'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 90),
      itemCount: _isi.length,
      itemBuilder: (context, i) {
        final item = _isi[i];
        final url = (item['gambar_url'] ?? '').toString();
        return itemCard(
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: url.isEmpty
                    ? const Icon(Icons.image_outlined, color: AppColors.textMuted)
                    : Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(Icons.broken_image, color: AppColors.textMuted),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item['judul'] ?? '(tanpa judul)',
                        style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.bold)),
                    Text(
                      'Urutan ${item['urutan']} • ${item['deskripsi'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              actionBtn('Edit', AppColors.primary, () => _showForm(existing: item)),
              const SizedBox(width: 6),
              actionBtn('Hapus', AppColors.danger, () => _hapus(item)),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text('${widget.bab['judul'] ?? ''}',
            style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: _loading || _error != null ? null : () => _showForm(),
        icon: const Icon(Icons.add, color: AppColors.textOnPrimary),
        label: const Text('Tambah Isi', style: TextStyle(color: AppColors.textOnPrimary)),
      ),
      body: _buildBody(),
    );
  }
}

// ============================================================
// 6. MANAGEMENT KUIS
// ============================================================

class ManagementKuisPage extends StatefulWidget {
  const ManagementKuisPage({super.key});

  @override
  State<ManagementKuisPage> createState() => _ManagementKuisPageState();
}

class _ManagementKuisPageState extends State<ManagementKuisPage> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _kuis = [];
  List<Map<String, dynamic>> _materi = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _db
          .from('kuis')
          .select('*, soal(count)')
          .order('created_at', ascending: true);
      final materi = await _db
          .from('materi')
          .select('id, judul')
          .order('urutan', ascending: true);
      if (!mounted) return;
      setState(() {
        _kuis = List<Map<String, dynamic>>.from(data);
        _materi = List<Map<String, dynamic>>.from(materi);
        _loading = false;
      });
    } catch (e) {
      debugPrint('Gagal memuat kuis: $e');
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat kuis.';
        _loading = false;
      });
    }
  }

  int _jumlahSoal(Map<String, dynamic> k) {
    final s = k['soal'];
    if (s is List && s.isNotEmpty && s.first is Map) {
      return ((s.first as Map)['count'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  String? _judulMateri(dynamic id) {
    if (id == null) return null;
    for (final m in _materi) {
      if (m['id'] == id) return m['judul']?.toString();
    }
    return null;
  }

  Future<void> _showForm({Map<String, dynamic>? existing}) async {
    final judul = TextEditingController(text: existing?['judul'] ?? '');
    final xp = TextEditingController(text: '${existing?['xp_reward'] ?? 10}');
    String tipe = (existing?['tipe'] ?? 'kuis').toString();
    String? materiId = existing?['materi_id']?.toString();
    String? err;
    bool saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            Future<void> simpan() async {
              final j = judul.text.trim();
              final x = int.tryParse(xp.text.trim());
              if (j.isEmpty) {
                setModal(() => err = 'Judul wajib diisi');
                return;
              }
              if (x == null || x < 0) {
                setModal(() => err = 'XP harus berupa angka');
                return;
              }
              setModal(() {
                saving = true;
                err = null;
              });
              final payload = {
                'judul': j,
                'tipe': tipe,
                'xp_reward': x,
                'materi_id': materiId,
              };
              try {
                if (existing == null) {
                  await _db.from('kuis').insert(payload);
                } else {
                  final res = await _db
                      .from('kuis')
                      .update(payload)
                      .eq('id', existing['id'])
                      .select();
                  if (res.isEmpty) throw Exception('ditolak');
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                debugPrint('Gagal menyimpan kuis: $e');
                if (!ctx.mounted) return;
                setModal(() {
                  saving = false;
                  err = 'Gagal menyimpan. Cek izin admin (RLS) di Supabase.';
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(existing == null ? 'Tambah Kuis' : 'Edit Kuis',
                        style: AppTextStyles.titleLarge),
                    const SizedBox(height: 16),
                    TextField(
                      controller: judul,
                      decoration: const InputDecoration(labelText: 'Judul kuis'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: tipe,
                      decoration: const InputDecoration(labelText: 'Jenis'),
                      items: const [
                        DropdownMenuItem(value: 'kuis', child: Text('Kuis')),
                        DropdownMenuItem(value: 'latihan', child: Text('Latihan')),
                      ],
                      onChanged: (v) => setModal(() => tipe = v ?? 'kuis'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: materiId,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Materi terkait (opsional)'),
                      items: [
                        const DropdownMenuItem<String?>(
                            value: null, child: Text('Tanpa materi')),
                        ..._materi.map((m) => DropdownMenuItem<String?>(
                              value: m['id'].toString(),
                              child: Text(m['judul']?.toString() ?? '',
                                  overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (v) => setModal(() => materiId = v),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: xp,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'XP hadiah'),
                    ),
                    const SizedBox(height: 12),
                    if (err != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(err!, style: const TextStyle(color: AppColors.danger)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: saving ? null : simpan,
                        child: Text(
                          saving ? 'Menyimpan...' : 'Simpan',
                          style: const TextStyle(
                            color: AppColors.textOnPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      toast(context, existing == null ? 'Kuis ditambahkan' : 'Kuis diperbarui');
      _load();
    }
  }

  Future<void> _hapus(Map<String, dynamic> k) async {
    final n = _jumlahSoal(k);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kuis?'),
        content: Text(n > 0
            ? '"${k['judul']}" beserta $n soal di dalamnya akan dihapus permanen.'
            : '"${k['judul']}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      // soal tidak ikut terhapus otomatis, jadi hapus dulu
      await _db.from('soal').delete().eq('kuis_id', k['id']);
      final res = await _db.from('kuis').delete().eq('id', k['id']).select();
      if (res.isEmpty) throw Exception('ditolak');
      if (!mounted) return;
      toast(context, '"${k['judul']}" dihapus');
      _load();
    } on PostgrestException catch (e) {
      debugPrint('Gagal menghapus kuis: $e');
      if (!mounted) return;
      toast(
        context,
        e.code == '23503'
            ? 'Tidak bisa dihapus: sudah ada hasil kuis pengguna.'
            : 'Gagal menghapus: ${e.message}',
      );
      _load();
    } catch (e) {
      debugPrint('Gagal menghapus kuis: $e');
      if (!mounted) return;
      toast(context, 'Gagal menghapus. Cek izin admin di Supabase.');
    }
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (_kuis.isEmpty) {
      return const Center(child: Text('Belum ada kuis. Tekan "Tambah Kuis".'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: _kuis.length,
        itemBuilder: (context, i) {
          final k = _kuis[i];
          final materi = _judulMateri(k['materi_id']);
          final jenis = (k['tipe'] ?? 'kuis').toString() == 'latihan' ? 'Latihan' : 'Kuis';
          return itemCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: AppColors.purpleSoft,
                      borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.assignment, color: AppColors.secondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(k['judul'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelMedium
                              .copyWith(fontWeight: FontWeight.bold)),
                      Text(
                        '$jenis • ${_jumlahSoal(k)} soal • ${k['xp_reward']} XP'
                        '${materi == null ? '' : ' • $materi'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSmall.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                actionBtn('Soal', AppColors.secondary, () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SoalKuisPage(kuis: k)),
                  );
                  _load(); // jumlah soal bisa berubah
                }),
                const SizedBox(width: 6),
                actionBtn('Edit', AppColors.primary, () => _showForm(existing: k)),
                const SizedBox(width: 6),
                actionBtn('Hapus', AppColors.danger, () => _hapus(k)),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text('Management Kuis', style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: _loading ? null : () => _showForm(),
        icon: const Icon(Icons.add, color: AppColors.textOnPrimary),
        label: const Text('Tambah Kuis', style: TextStyle(color: AppColors.textOnPrimary)),
      ),
      body: _buildBody(),
    );
  }
}

// ============================================================
// SOAL KUIS (tabel soal)
//    Soal di dalam sebuah kuis: pertanyaan, pilihan, jawaban benar
// ============================================================

class SoalKuisPage extends StatefulWidget {
  const SoalKuisPage({super.key, required this.kuis});

  final Map<String, dynamic> kuis;

  @override
  State<SoalKuisPage> createState() => _SoalKuisPageState();
}

class _SoalKuisPageState extends State<SoalKuisPage> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _soal = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // opsi di database bertipe jsonb: bisa list, bisa map
  List<String> _opsiList(dynamic raw) {
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is Map) return raw.values.map((e) => e.toString()).toList();
    return <String>[];
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _db
          .from('soal')
          .select()
          .eq('kuis_id', widget.kuis['id'])
          .order('urutan', ascending: true);
      if (!mounted) return;
      setState(() {
        _soal = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      debugPrint('Gagal memuat soal: $e');
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat soal.';
        _loading = false;
      });
    }
  }

  Future<void> _showForm({Map<String, dynamic>? existing}) async {
    final tipeAwal = (existing?['tipe'] ?? 'teks').toString();
    final awalGambar = existing != null && tipeAwal != 'teks';

    final pertanyaan = TextEditingController(text: existing?['pertanyaan'] ?? '');
    final penjelasan = TextEditingController(text: existing?['penjelasan'] ?? '');
    final gambar = TextEditingController(text: existing?['gambar_pertanyaan'] ?? '');

    final opsiAwal = existing == null ? <String>[] : _opsiList(existing['opsi']);
    final gambarAwal = existing == null ? <String>[] : _opsiList(existing['opsi_gambar']);
    final teksAwal = awalGambar ? <String>[] : opsiAwal;
    final urlAwal = !awalGambar ? <String>[] : (gambarAwal.isNotEmpty ? gambarAwal : opsiAwal);

    bool modeGambar = awalGambar;
    final opsiCtrl = List.generate(
      teksAwal.length < 4 ? 4 : teksAwal.length,
      (i) => TextEditingController(text: i < teksAwal.length ? teksAwal[i] : ''),
    );
    final gambarCtrl = List.generate(
      urlAwal.length < 4 ? 4 : urlAwal.length,
      (i) => TextEditingController(text: i < urlAwal.length ? urlAwal[i] : ''),
    );

    int? benarTeks;
    int? benarGambar;
    if (existing != null) {
      final jb = (existing['jawaban_benar'] ?? '').toString();
      if (awalGambar) {
        var idx = opsiAwal.indexOf(jb);
        if (idx < 0) idx = gambarAwal.indexOf(jb);
        if (idx >= 0 && idx < urlAwal.length) benarGambar = idx;
      } else {
        final idx = teksAwal.indexOf(jb);
        if (idx >= 0) benarTeks = idx;
      }
    }

    final berikutnya = _soal.isEmpty ? 1 : ((_soal.last['urutan'] as num).toInt() + 1);
    final urutan = TextEditingController(text: '${existing?['urutan'] ?? berikutnya}');
    String? err;
    bool saving = false;
    int? uploadingIdx; // -1 = gambar pertanyaan, 0.. = gambar pilihan

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            // Pilih gambar dari galeri, upload ke Storage, kembalikan link publik
            Future<String?> unggah(int slot) async {
              setModal(() {
                uploadingIdx = slot;
                err = null;
              });
              try {
                final file =
                    await ImagePicker().pickImage(source: ImageSource.gallery);
                if (file == null) {
                  if (ctx.mounted) setModal(() => uploadingIdx = null);
                  return null;
                }
                const mimeTipe = {
                  'jpg': 'image/jpeg',
                  'jpeg': 'image/jpeg',
                  'png': 'image/png',
                  'gif': 'image/gif',
                  'webp': 'image/webp',
                };
                final ext = file.name.split('.').last.toLowerCase();
                final bytes = await file.readAsBytes();
                String? pesan;
                if (!mimeTipe.containsKey(ext)) {
                  pesan = 'Format harus JPG, PNG, GIF, atau WEBP';
                } else if (bytes.length > 5 * 1024 * 1024) {
                  pesan = 'Ukuran gambar maksimal 5 MB';
                }
                if (pesan != null) {
                  if (ctx.mounted) {
                    setModal(() {
                      uploadingIdx = null;
                      err = pesan;
                    });
                  }
                  return null;
                }
                final path = 'soal/${DateTime.now().microsecondsSinceEpoch}.$ext';
                final bucket = _db.storage.from('materi');
                await bucket.uploadBinary(
                  path,
                  bytes,
                  fileOptions: FileOptions(contentType: mimeTipe[ext]),
                );
                if (!ctx.mounted) return null;
                setModal(() => uploadingIdx = null);
                return bucket.getPublicUrl(path);
              } catch (e) {
                debugPrint('Gagal upload gambar soal: $e');
                if (!ctx.mounted) return null;
                setModal(() {
                  uploadingIdx = null;
                  err = 'Gagal upload. Cek bucket dan izin Storage di Supabase.';
                });
                return null;
              }
            }

            Future<void> simpan() async {
              final p = pertanyaan.text.trim();
              final g = gambar.text.trim();
              final u = int.tryParse(urutan.text.trim());
              if (p.isEmpty && g.isEmpty) {
                setModal(() => err = 'Pertanyaan atau gambar pertanyaan wajib diisi');
                return;
              }
              if (u == null) {
                setModal(() => err = 'Urutan harus berupa angka');
                return;
              }

              final sumber = modeGambar ? gambarCtrl : opsiCtrl;
              final terpilih = modeGambar ? benarGambar : benarTeks;
              final opsi = <String>[];
              int? benarBaru;
              for (var i = 0; i < sumber.length; i++) {
                final t = sumber[i].text.trim();
                if (t.isEmpty) continue;
                if (terpilih == i) benarBaru = opsi.length;
                opsi.add(t);
              }
              if (opsi.length < 2) {
                setModal(() => err = modeGambar
                    ? 'Isi minimal 2 pilihan gambar'
                    : 'Isi minimal 2 pilihan jawaban');
                return;
              }
              if (benarBaru == null) {
                setModal(() => err =
                    'Pilih jawaban yang benar (tap bulatan di samping pilihan)');
                return;
              }

              setModal(() {
                saving = true;
                err = null;
              });
              final payload = <String, dynamic>{
                'kuis_id': widget.kuis['id'],
                'pertanyaan': p,
                'gambar_pertanyaan': g.isEmpty ? null : g,
                'penjelasan': penjelasan.text.trim(),
                'urutan': u,
                'opsi': opsi,
                'jawaban_benar': opsi[benarBaru],
                'tipe': modeGambar ? (awalGambar ? tipeAwal : 'gambar') : 'teks',
                'opsi_gambar': modeGambar ? opsi : <String>[],
              };
              try {
                if (existing == null) {
                  await _db.from('soal').insert(payload);
                } else {
                  final res = await _db
                      .from('soal')
                      .update(payload)
                      .eq('id', existing['id'])
                      .select();
                  if (res.isEmpty) throw Exception('ditolak');
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                debugPrint('Gagal menyimpan soal: $e');
                if (!ctx.mounted) return;
                setModal(() {
                  saving = false;
                  err = 'Gagal menyimpan. Cek izin admin (RLS) di Supabase.';
                });
              }
            }

            final sibuk = saving || uploadingIdx != null;

            // Satu baris pilihan bergambar
            Widget barisGambar(int i) {
              final url = gambarCtrl[i].text.trim();
              Widget preview;
              if (url.isEmpty) {
                preview = const Icon(Icons.image_outlined, color: AppColors.textMuted);
              } else if (url.startsWith('http')) {
                preview = Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.broken_image, color: AppColors.textMuted),
                );
              } else {
                preview = Center(
                  child: Text(url,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 9),
                      overflow: TextOverflow.ellipsis),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => setModal(() => benarGambar = i),
                      icon: Icon(
                        benarGambar == i
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: benarGambar == i ? AppColors.success : AppColors.textMuted,
                      ),
                    ),
                    Container(
                      width: 64,
                      height: 64,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: preview,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pilihan ${String.fromCharCode(65 + i)}',
                              style: AppTextStyles.labelMedium
                                  .copyWith(fontWeight: FontWeight.bold)),
                          Wrap(
                            spacing: 4,
                            children: [
                              OutlinedButton(
                                onPressed: sibuk
                                    ? null
                                    : () async {
                                        final hasil = await unggah(i);
                                        if (hasil != null && ctx.mounted) {
                                          setModal(() => gambarCtrl[i].text = hasil);
                                        }
                                      },
                                child: Text(uploadingIdx == i
                                    ? 'Mengupload...'
                                    : (url.isEmpty ? 'Pilih Gambar' : 'Ganti')),
                              ),
                              if (url.isNotEmpty)
                                TextButton(
                                  onPressed: sibuk
                                      ? null
                                      : () => setModal(() => gambarCtrl[i].clear()),
                                  child: const Text('Hapus'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(existing == null ? 'Tambah Soal' : 'Edit Soal',
                        style: AppTextStyles.titleLarge),
                    const SizedBox(height: 16),
                    TextField(
                      controller: pertanyaan,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Pertanyaan'),
                    ),
                    const SizedBox(height: 12),
                    if (gambar.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Image.network(
                          gambar.text,
                          height: 120,
                          errorBuilder: (context, error, stackTrace) =>
                              const Text('Gambar tidak bisa ditampilkan'),
                        ),
                      ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: sibuk
                              ? null
                              : () async {
                                  final hasil = await unggah(-1);
                                  if (hasil != null && ctx.mounted) {
                                    setModal(() => gambar.text = hasil);
                                  }
                                },
                          icon: const Icon(Icons.upload),
                          label: Text(uploadingIdx == -1
                              ? 'Mengupload...'
                              : 'Gambar Pertanyaan'),
                        ),
                        if (gambar.text.isNotEmpty)
                          TextButton(
                            onPressed: sibuk ? null : () => setModal(() => gambar.clear()),
                            child: const Text('Hapus gambar'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('Pilihan jawaban berupa:',
                        style: AppTextStyles.labelMedium
                            .copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Teks')),
                        ButtonSegment(value: true, label: Text('Gambar')),
                      ],
                      selected: {modeGambar},
                      onSelectionChanged: (s) => setModal(() => modeGambar = s.first),
                    ),
                    const SizedBox(height: 8),
                    Text('Tap bulatan untuk menandai jawaban yang benar',
                        style: AppTextStyles.labelSmall
                            .copyWith(color: AppColors.textMuted)),
                    const SizedBox(height: 4),
                    if (modeGambar)
                      ...List.generate(gambarCtrl.length, barisGambar)
                    else
                      ...List.generate(
                        opsiCtrl.length,
                        (i) => Row(
                          children: [
                            IconButton(
                              onPressed: () => setModal(() => benarTeks = i),
                              icon: Icon(
                                benarTeks == i
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: benarTeks == i
                                    ? AppColors.success
                                    : AppColors.textMuted,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: opsiCtrl[i],
                                decoration: InputDecoration(
                                  labelText: 'Pilihan ${String.fromCharCode(65 + i)}',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: penjelasan,
                      maxLines: 2,
                      decoration: const InputDecoration(
                          labelText: 'Penjelasan jawaban (opsional)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: urutan,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Urutan'),
                    ),
                    const SizedBox(height: 12),
                    if (err != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(err!, style: const TextStyle(color: AppColors.danger)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: sibuk ? null : simpan,
                        child: Text(
                          saving ? 'Menyimpan...' : 'Simpan',
                          style: const TextStyle(
                            color: AppColors.textOnPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      toast(context, existing == null ? 'Soal ditambahkan' : 'Soal diperbarui');
      _load();
    }
  }

  Future<void> _hapus(Map<String, dynamic> s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus soal?'),
        content: const Text('Soal ini akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await _db.from('soal').delete().eq('id', s['id']).select();
      if (res.isEmpty) throw Exception('ditolak');
      if (!mounted) return;
      toast(context, 'Soal dihapus');
      _load();
    } catch (e) {
      debugPrint('Gagal menghapus soal: $e');
      if (!mounted) return;
      toast(context, 'Gagal menghapus. Cek izin admin di Supabase.');
    }
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (_soal.isEmpty) {
      return const Center(child: Text('Belum ada soal. Tekan "Tambah Soal".'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 90),
      itemCount: _soal.length,
      itemBuilder: (context, i) {
        final s = _soal[i];
        final url = (s['gambar_pertanyaan'] ?? '').toString();
        final pertanyaan = (s['pertanyaan'] ?? '').toString();
        return itemCard(
          child: Row(
            children: [
              if (url.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.broken_image, color: AppColors.textMuted),
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pertanyaan.isEmpty ? '(pertanyaan bergambar)' : pertanyaan,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      (s['tipe'] ?? 'teks').toString() == 'teks'
                          ? 'Urutan ${s['urutan']} • Jawaban: ${s['jawaban_benar'] ?? '-'}'
                          : 'Urutan ${s['urutan']} • Pilihan berupa gambar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              actionBtn('Edit', AppColors.primary, () => _showForm(existing: s)),
              const SizedBox(width: 6),
              actionBtn('Hapus', AppColors.danger, () => _hapus(s)),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text(widget.kuis['judul'] ?? 'Soal Kuis',
            style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: _loading || _error != null ? null : () => _showForm(),
        icon: const Icon(Icons.add, color: AppColors.textOnPrimary),
        label: const Text('Tambah Soal', style: TextStyle(color: AppColors.textOnPrimary)),
      ),
      body: _buildBody(),
    );
  }
}

// ============================================================
// 7. BROADCAST NOTIFIKASI
// ============================================================

class BroadcastNotifikasiPage extends StatefulWidget {
  const BroadcastNotifikasiPage({super.key});

  @override
  State<BroadcastNotifikasiPage> createState() =>
      _BroadcastNotifikasiPageState();
}

class _BroadcastNotifikasiPageState extends State<BroadcastNotifikasiPage> {
  final AdminService _service = AdminService();
  final TextEditingController _judul = TextEditingController();
  final TextEditingController _isi = TextEditingController();
  String _target = 'Semua Pengguna';
  bool _mengirim = false;

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    _judul.dispose();
    _isi.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    final judul = _judul.text.trim();
    final isi = _isi.text.trim();
    if (judul.isEmpty || isi.isEmpty) {
      toast(context, 'Judul dan isi pengumuman wajib diisi.',
          type: AppSnackType.warning);
      return;
    }
    final ok = await showAppDialog(
      context,
      title: 'Kirim pengumuman?',
      message: 'Pesan akan dikirim ke $_target.',
      icon: Icons.campaign_rounded,
      confirmLabel: 'Kirim',
    );
    if (ok != true) return;

    setState(() => _mengirim = true);
    try {
      final jumlah = await _service.kirimBroadcast(
          judul: judul, isi: isi, target: _target);
      if (!mounted) return;
      _judul.clear();
      _isi.clear();
      toast(context, 'Pengumuman terkirim ke $jumlah pengguna.',
          type: AppSnackType.success);
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return adminPage(
      context: context,
      title: 'Broadcast Notifikasi',
      subtitle: 'Pengumuman akan masuk ke notifikasi aplikasi pengguna',
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Target Penerima',
              style: AppTextStyles.labelMedium
                  .copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _target,
            isExpanded: true,
            decoration: _fieldDeco('Target'),
            items: const [
              'Semua Pengguna',
              'Hanya Pembelajar',
              'Hanya Mentor Tuli',
            ].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
            onChanged: (v) => setState(() => _target = v ?? _target),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _judul,
            decoration: _fieldDeco('Judul pengumuman'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _isi,
            maxLines: 5,
            decoration: _fieldDeco('Isi pengumuman...'),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _mengirim ? null : _kirim,
              icon: _mengirim
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 20),
              label: Text(_mengirim ? 'Mengirim...' : 'Kirim Sekarang'),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// 8. BANNER & PROMO
// ============================================================

class BannerPromoPage extends StatefulWidget {
  const BannerPromoPage({super.key});

  @override
  State<BannerPromoPage> createState() => _BannerPromoPageState();
}

class _BannerPromoPageState extends State<BannerPromoPage> {
  final AdminService _service = AdminService();

  AdminList<BannerItem> _list = AdminList.kosongBelumSiap.cast();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.fetchBanner();
      if (!mounted) return;
      setState(() => _list = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _tambah() async {
    final judul = TextEditingController();
    final simpan = await showAppDialog(
      context,
      title: 'Tambah Banner',
      icon: Icons.campaign_rounded,
      confirmLabel: 'Simpan',
      content: _field(judul, 'Judul banner promo'),
    );
    final teks = judul.text.trim();
    judul.dispose();
    if (simpan != true) return;
    if (teks.isEmpty) {
      if (!mounted) return;
      toast(context, 'Judul banner wajib diisi.', type: AppSnackType.warning);
      return;
    }
    try {
      await _service.simpanBanner(teks);
      await _service.catatLog('Menambah banner "$teks"');
      if (!mounted) return;
      toast(context, 'Banner ditambahkan.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  Future<void> _toggle(BannerItem item, bool aktif) async {
    try {
      await _service.setBannerAktif(item.id, aktif);
      await _service.catatLog(
        '${aktif ? 'Mengaktifkan' : 'Menonaktifkan'} banner "${item.judul}"',
      );
      if (!mounted) return;
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  Future<void> _hapus(BannerItem item) async {
    final ok = await showAppDialog(
      context,
      title: 'Hapus banner?',
      message: '"${item.judul}" akan dihapus permanen.',
      icon: Icons.delete_outline_rounded,
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (ok != true) return;
    try {
      await _service.hapusBanner(item.id);
      await _service.catatLog('Menghapus banner "${item.judul}"');
      if (!mounted) return;
      toast(context, 'Banner dihapus.', type: AppSnackType.success);
      _muat();
    } catch (e) {
      if (!mounted) return;
      toast(context, _pesan(e), type: AppSnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: AppColors.textPrimary),
        title: Text('Banner & Promo', style: AppTextStyles.headlineSmall),
      ),
      floatingActionButton: AppFab(
        label: 'Banner',
        onPressed: _tambah,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: banners.length,
        itemBuilder: (context, i) {
          final b = banners[i];
          return itemCard(
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppColors.pinkSoft, AppColors.purpleSoft]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.campaign, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b['title'], style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.bold)),
                      Text(b['active'] ? 'Aktif ditampilkan' : 'Nonaktif',
                          style: AppTextStyles.labelSmall.copyWith(
                              color: b['active'] ? AppColors.success : AppColors.textMuted)),
                    ],
                  ),
                ),
                Switch(
                  value: b['active'],
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setState(() => b['active'] = v),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: adminAsync<BannerItem>(
          loading: _loading,
          error: _error,
          tabelSiap: _list.tabelTersedia || _loading,
          data: _list.data,
          onRetry: _muat,
          emptyTitle: 'Belum ada banner',
          emptyMessage: 'Tambahkan banner promo pertama lewat tombol di bawah.',
          builder: (data) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 100, top: 4),
            itemCount: data.length,
            itemBuilder: (context, i) {
              final b = data[i];
              return itemCard(
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.pinkSoft, AppColors.purpleSoft],
                        ),
                        borderRadius: BorderRadius.circular(AppRadii.sm),
                      ),
                      child: const Icon(Icons.campaign_rounded,
                          color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.judul,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            b.aktif ? 'Aktif ditampilkan' : 'Nonaktif',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: b.aktif
                                  ? AppColors.success
                                  : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: b.aktif,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => _toggle(b, v),
                    ),
                    actionBtn('Hapus', AppColors.danger, () => _hapus(b)),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 9. LOG AKTIVITAS ADMIN
// ============================================================

class LogAktivitasPage extends StatefulWidget {
  const LogAktivitasPage({super.key});

  @override
  State<LogAktivitasPage> createState() => _LogAktivitasPageState();
}

class _LogAktivitasPageState extends State<LogAktivitasPage> {
  final AdminService _service = AdminService();

  AdminList<LogItem> _list = AdminList.kosongBelumSiap.cast();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.fetchLog();
      if (!mounted) return;
      setState(() => _list = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _pesan(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return adminPage(
      context: context,
      title: 'Log Aktivitas Admin',
      subtitle: '${_list.data.length} aksi terakhir',
      child: RefreshIndicator(
        onRefresh: _muat,
        child: adminAsync<LogItem>(
          loading: _loading,
          error: _error,
          tabelSiap: _list.tabelTersedia || _loading,
          data: _list.data,
          onRetry: _muat,
          emptyTitle: 'Belum ada log',
          emptyMessage: 'Belum ada aktivitas admin yang tercatat.',
          builder: (data) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: data.length,
            itemBuilder: (context, i) {
              final l = data[i];
              return itemCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.receipt_long_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${l.adminNama} — ${l.aksi}',
                            style: AppTextStyles.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l.waktu,
                            style: AppTextStyles.labelSmall
                                .copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Field helper
// ============================================================

InputDecoration _fieldDeco(String hint) => InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppColors.fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.sm),
        borderSide: BorderSide.none,
      ),
    );

Widget _field(
  TextEditingController controller,
  String hint, {
  int maxLines = 1,
  TextInputType? keyboard,
}) {
  return TextField(
    controller: controller,
    maxLines: maxLines,
    keyboardType: keyboard,
    decoration: _fieldDeco(hint),
  );
}
