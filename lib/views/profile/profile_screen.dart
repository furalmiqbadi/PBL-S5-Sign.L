import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/nama_tampil.dart';
import '../../models/profil_model.dart';
import '../../services/profil_service.dart';
import '../auth/auth_views.dart' show konfirmasiKeluar;
import '../edit/edit_profile_screen.dart';
import '../home/katalog_materi_page.dart' show progresBelajarBerubah;
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_ui.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/share_sheet.dart';
import '../widgets/user_avatar.dart';

/// Halaman Profil pengguna: identitas, statistik belajar, dan progres modul.
///
/// Semua angka diambil dari Supabase: profil dari tabel `profiles` dan
/// progres modul dari `materi`, `bab_materi`, dan `progres_bab`.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfilService _profilService = ProfilService();

  ProfilPengguna? _profil;
  List<_ModulProgres> _modul = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    ProfilService.perubahan.addListener(_saatProfilBerubah);
    progresBelajarBerubah.addListener(_saatProgresBerubah);
    _muat();
  }

  @override
  void dispose() {
    ProfilService.perubahan.removeListener(_saatProfilBerubah);
    progresBelajarBerubah.removeListener(_saatProgresBerubah);
    super.dispose();
  }

  void _saatProfilBerubah() {
    if (mounted) _muat(force: true);
  }

  void _saatProgresBerubah() {
    if (mounted) _muat(force: true);
  }

  /// Progres tiap materi = jumlah bab selesai dibagi jumlah seluruh bab.
  /// Sumbernya sama dengan penguncian bab di katalog materi.
  Future<List<_ModulProgres>> _muatModul() async {
    final client = Supabase.instance.client;
    final materi = await client
        .from('materi')
        .select('id, judul')
        .eq('is_published', true)
        .order('urutan', ascending: true);
    final babs = await client.from('bab_materi').select('id, materi_id');

    final userId = client.auth.currentUser?.id;
    var selesai = <String>{};
    if (userId != null) {
      final progres = await client
          .from('progres_bab')
          .select('bab_id')
          .eq('user_id', userId);
      selesai = progres.map<String>((r) => r['bab_id'].toString()).toSet();
    }

    return [
      for (var i = 0; i < materi.length; i++)
        () {
          final milik = babs.where(
            (b) => b['materi_id'].toString() == materi[i]['id'].toString(),
          );
          final judul = (materi[i]['judul'] as String?)?.trim() ?? '';
          return _ModulProgres(
            nomor: '${i + 1}',
            judul: judul.isEmpty ? 'Tanpa judul' : judul,
            totalBab: milik.length,
            babSelesai: milik
                .where((b) => selesai.contains(b['id'].toString()))
                .length,
          );
        }(),
    ];
  }

  Future<void> _muat({bool force = false}) async {
    if (_profil == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      // Profil dari cache & progres modul diambil paralel agar tab Profil cepat.
      final profilFuture = _profilService.profilSaya(force: force);
      final modulFuture = _muatModul();
      final hasil = await Future.wait<Object?>([profilFuture, modulFuture]);
      final profil = hasil[0] as ProfilPengguna?;
      final modul = hasil[1] as List<_ModulProgres>;
      if (!mounted) return;
      setState(() {
        _profil = profil;
        _modul = modul;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String get _nama => _profil?.nama ?? labelNamaNetral;
  String get _username =>
      (_profil?.username ?? '').isEmpty ? '' : _profil!.usernameText;
  String? get _avatar =>
      (_profil?.avatarUrl ?? '').isEmpty ? null : _profil!.avatarUrl;

  void _bagikan() {
    final teks = _profil == null
        ? 'Aku belajar bahasa isyarat BISINDO di Sign.L!'
        : 'Aku sudah mengumpulkan ${ProfilPengguna.formatAngka(_profil!.xp)} XP '
            'dan ${ProfilPengguna.formatAngka(_profil!.points)} poin di Sign.L!';
    showShareSheet(context, text: teks);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _muat(force: true),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                AppBottomNavBar.reservedSpace(context) + 16,
              ),
              children: [
                if (_error != null) ...[
                  _buildPesan(
                    icon: Icons.cloud_off_rounded,
                    title: 'Gagal memuat profil',
                    message: _error!,
                  ),
                  const SizedBox(height: 24),
                ] else ...[
                  _buildProfileHeader(context),
                  const SizedBox(height: 28),
                  _buildSectionTitle(
                    icon: Icons.insights_rounded,
                    title: 'Statistik Belajar',
                    iconColor: AppColors.primary,
                    trailing: IconButton(
                      tooltip: 'Bagikan pencapaian',
                      icon: const Icon(
                        Icons.ios_share_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      onPressed: _bagikan,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildAchievementsRow(),
                  const SizedBox(height: 28),
                  _buildSectionTitle(
                    icon: Icons.school_rounded,
                    title: 'Modul & Progres Isyarat',
                    iconColor: AppColors.primary,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.fieldFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_modul.length} Modul',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_modul.isEmpty)
                    _buildPesan(
                      icon: Icons.menu_book_outlined,
                      title: 'Belum ada modul',
                      message: 'Materi akan muncul di sini setelah admin '
                          'menambahkannya.',
                    )
                  else
                    ..._modul.map(
                      (modul) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildModuleCard(modul),
                      ),
                    ),
                  const SizedBox(height: 24),
                  _buildKeluar(),
                  const SizedBox(height: 24),
                ],
              ],
            ),
    );
  }

  /// Tombol keluar diletakkan di tab Profil agar mudah dijangkau tanpa
  /// harus membuka halaman Pengaturan.
  Widget _buildKeluar() {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: () => konfirmasiKeluar(context),
        icon: const Icon(Icons.logout_rounded, size: 18),
        label: const Text('Keluar dari Akun'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.danger,
          backgroundColor: AppColors.dangerSoft,
          side: BorderSide(color: AppColors.danger.withValues(alpha: 0.22)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.pinkSoft,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surface,
                ),
                child: UserAvatar(
                  imageUrl: _avatar,
                  name: _nama,
                  size: 80,
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              right: 2,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                _nama,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headlineSmall.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: AppColors.pinkSoft,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  );
                  if (mounted) _muat();
                },
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          _username.isEmpty ? (_profil?.roleLabel ?? 'Pembelajar') : _username,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
    required Color iconColor,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildAchievementsRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildStatCard(
          icon: Icons.local_fire_department_rounded,
          iconBg: AppColors.orangeSoft,
          iconColor: AppColors.tertiary,
          value: '${_profil?.streak ?? 0}',
          label: 'Hari Streak',
        ),
        _buildStatCard(
          icon: Icons.bolt_rounded,
          iconBg: AppColors.purpleSoft,
          iconColor: AppColors.secondary,
          value: ProfilPengguna.formatAngka(_profil?.xp ?? 0),
          label: 'Total XP',
        ),
        _buildStatCard(
          icon: Icons.stars_rounded,
          iconBg: AppColors.pinkSoft,
          iconColor: AppColors.primary,
          value: ProfilPengguna.formatAngka(_profil?.points ?? 0),
          label: 'Poin',
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
          borderRadius: AppRadii.lg,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModuleCard(_ModulProgres modul) {
    final percent = (modul.progres * 100).round();
    final selesai = modul.selesai;
    final color = selesai ? AppColors.secondary : AppColors.primary;
    final bg = selesai ? AppColors.purpleSoft : AppColors.pinkSoft;
    final subtitle = modul.totalBab == 0
        ? 'Belum ada bab'
        : '${modul.babSelesai}/${modul.totalBab} bab selesai';

    return AppCard(
      padding: const EdgeInsets.all(18),
      borderRadius: AppRadii.xl,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                alignment: Alignment.center,
                child: Text(
                  modul.nomor,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      modul.judul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                selesai ? 'Selesai' : '$percent%',
                style: AppTextStyles.labelLarge.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: modul.progres,
              minHeight: 6,
              backgroundColor: AppColors.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPesan({
    required IconData icon,
    required String title,
    required String message,
  }) {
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
            onPressed: () => _muat(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Muat ulang'),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan progres satu materi untuk tab Profil.
class _ModulProgres {
  const _ModulProgres({
    required this.nomor,
    required this.judul,
    required this.totalBab,
    required this.babSelesai,
  });

  final String nomor;
  final String judul;
  final int totalBab;
  final int babSelesai;

  double get progres => totalBab == 0 ? 0 : babSelesai / totalBab;
  bool get selesai => totalBab > 0 && babSelesai == totalBab;
}