import 'package:material_ui/material_ui.dart';

import '../../models/profil_model.dart';
import '../../services/profil_service.dart';
import '../../services/toko_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_background.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_ui.dart';

/// Toko: tukar poin dengan item bantuan belajar.
class TokoPage extends StatefulWidget {
  const TokoPage({super.key});

  @override
  State<TokoPage> createState() => _TokoPageState();
}

class _TokoPageState extends State<TokoPage> {
  final TokoService _toko = TokoService();
  final ProfilService _profilService = ProfilService();

  List<TokoItem> _items = const [];
  ProfilPengguna? _profil;
  bool _loading = true;
  String? _error;
  String? _membeli;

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
      final items = await _toko.fetchItems();
      final profil = await _profilService.profilSaya(force: true);
      if (!mounted) return;
      setState(() {
        _items = items;
        _profil = profil;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _beli(TokoItem item) async {
    final setuju = await showAppDialog(
      context,
      title: 'Beli ${item.nama}?',
      message: '${item.harga} poin akan dipotong dari saldo kamu.',
      icon: Icons.shopping_bag_outlined,
      confirmLabel: 'Beli',
    );
    if (setuju != true || !mounted) return;

    setState(() => _membeli = item.kode);
    try {
      final sisa = await _toko.beli(item.kode);
      final profil = await _profilService.profilSaya(force: true);
      if (!mounted) return;
      setState(() => _profil = profil);
      showAppSnackBar(
        context,
        '${item.nama} berhasil dibeli. Sisa $sisa poin.',
        type: AppSnackType.success,
      );
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        type: AppSnackType.error,
      );
    } finally {
      if (mounted) setState(() => _membeli = null);
    }
  }

  IconData _ikon(String kode) {
    if (kode.startsWith('freeze_streak')) return Icons.ac_unit_rounded;
    if (kode.startsWith('buka_materi')) return Icons.lock_open_rounded;
    if (kode == 'pulihkan_streak') return Icons.restore_rounded;
    return Icons.storefront_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              const AppScreenHeader(title: 'Toko'),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          AppCard(
            child: Column(
              children: [
                Text('Toko gagal dimuat', style: AppTextStyles.titleMedium),
                const SizedBox(height: 6),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySmall.copyWith(height: 1.5),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _muat,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final poin = _profil?.points ?? 0;
    return RefreshIndicator(
      onRefresh: _muat,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          _buildSaldo(poin),
          const SizedBox(height: 20),
          Text('Item tersedia', style: AppTextStyles.titleLarge),
          const SizedBox(height: 8),
          ..._buildDaftarItem(poin),
        ],
      ),
    );
  }

  Widget _buildSaldo(int poin) {
    return AppCard(
      color: AppColors.primary,
      borderColor: Colors.transparent,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: const Icon(Icons.diamond_rounded,
                color: AppColors.textOnPrimary),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Poin kamu',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.textOnPrimary.withValues(alpha: 0.85),
                ),
              ),
              Text(
                ProfilPengguna.formatAngka(poin),
                style: AppTextStyles.headlineSmall.copyWith(
                  color: AppColors.textOnPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Daftar item dikelompokkan per kategori; judul kategori hanya dicetak
  /// saat nilainya berubah agar daftar tetap ringkas.
  List<Widget> _buildDaftarItem(int poin) {
    final hasil = <Widget>[];
    String? kategori;
    for (final item in _items) {
      if (item.kategori != kategori) {
        kategori = item.kategori;
        hasil.add(Padding(
          padding: EdgeInsets.only(top: hasil.isEmpty ? 0 : 14, bottom: 8),
          child: Text(
            kategori,
            style: AppTextStyles.labelMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ));
      }
      hasil.add(_buildItem(item, poin));
    }
    return hasil;
  }

  int _dimiliki(TokoItem item) {
    if (item.kode.startsWith('freeze_streak')) {
      return _profil?.streakFreeze ?? 0;
    }
    if (item.kode.startsWith('buka_materi')) {
      return _profil?.bukaMateri ?? 0;
    }
    return 0;
  }

  Widget _buildItem(TokoItem item, int poin) {
    final cukup = poin >= item.harga;
    final memproses = _membeli == item.kode;
    final dimiliki = _dimiliki(item);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: cukup ? AppColors.pinkSoft : AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Icon(
                _ikon(item.kode),
                color: cukup ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(item.nama, style: AppTextStyles.titleSmall),
                      ),
                      if (item.jumlah > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.tertiary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            '×${item.jumlah}',
                            style: AppTextStyles.labelXSmall.copyWith(
                              color: AppColors.tertiary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.deskripsi,
                    style: AppTextStyles.bodySmall.copyWith(height: 1.35),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.diamond_rounded,
                          size: 14, color: AppColors.tertiary),
                      const SizedBox(width: 4),
                      Text(
                        '${item.harga} poin',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.tertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (dimiliki > 0) ...[
                        const SizedBox(width: 10),
                        Text(
                          'Dimiliki $dimiliki',
                          style: AppTextStyles.labelXSmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 38,
              child: FilledButton(
                onPressed: cukup && !memproses ? () => _beli(item) : null,
                child: memproses
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Beli'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
