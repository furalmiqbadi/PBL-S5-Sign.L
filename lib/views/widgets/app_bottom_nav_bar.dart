import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/nama_tampil.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'user_avatar.dart';

/// Satu tujuan di navigasi bawah Sign.L.
@immutable
class AppNavItem {
  final IconData? icon;

  /// Ikon saat item aktif (biasanya varian *filled/rounded*).
  /// Kosongkan bila item ini berupa foto profil atau memakai [svgAsset].
  final IconData? activeIcon;

  /// Path aset SVG (mis. `assets/images/komunitas.svg`).
  ///
  /// Bila diisi, ikon dirender dari SVG dan diwarnai otomatis mengikuti
  /// warna aktif/nonaktif. SVG sebaiknya memakai satu warna solid (mis.
  /// `fill="#000"`) agar hasil tint rapi.
  final String? svgAsset;

  /// Teks yang muncul di bawah ikon saat item aktif.
  /// `null` berarti item tidak pernah menampilkan label.
  final String? label;

  /// URL foto profil bulat. Hanya dipakai pada item foto profil
  /// (yaitu saat [icon] dan [svgAsset] kosong).
  final String? imageUrl;

  /// Nama pengguna; dipakai sebagai inisial saat [imageUrl] kosong/gagal.
  final String name;

  const AppNavItem({
    this.icon,
    this.activeIcon,
    this.svgAsset,
    this.label,
    this.imageUrl,
    this.name = labelNamaNetral,
  });

  /// True bila item ini dirender sebagai foto profil, bukan ikon.
  bool get isAvatar => icon == null && svgAsset == null;
}

/// Urutan tujuan: dua di kiri, Materi atau aksi admin di tengah, dua di kanan.
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.onCenterTap,
    this.centerIcon = Icons.add_rounded,
    this.centerLabel = 'Aksi',
  }) : assert(items.length == 4);

  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onCenterTap;
  final IconData centerIcon;
  final String centerLabel;

  static const int centerIndex = 2;
  static const double _height = 72;
  static const double _gap = 12;

  static double reservedSpace(BuildContext context) =>
      _height + _gap * 2 + MediaQuery.viewPaddingOf(context).bottom;

  static double barTopOffset(BuildContext context) => reservedSpace(context);

  @override
  Widget build(BuildContext context) {
    final destinations = [
      items[0],
      items[1],
      AppNavItem(icon: centerIcon, label: centerLabel),
      items[2],
      items[3],
    ];
    // Tanpa panel: hanya gradasi tipis dari transparan ke warna latar supaya
    // konten yang lewat di belakang ikon tetap terbaca.
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.background.withValues(alpha: 0),
            AppColors.background.withValues(alpha: 0.86),
            AppColors.background,
          ],
          stops: const [0, 0.32, 0.62],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, _gap, 16, _gap),
          child: Material(
            color: Colors.transparent,
            child: SizedBox(
              height: _height,
              child: Row(
                children: [
                  for (final (index, item) in destinations.indexed)
                    Expanded(
                      child: _destination(
                        item,
                        active: selectedIndex == index,
                        center: index == centerIndex,
                        onTap: index == centerIndex
                            ? onCenterTap
                            : () => onSelect(index),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _destination(
    AppNavItem item, {
    required bool active,
    required bool center,
    required VoidCallback onTap,
  }) {
    final color = active ? AppColors.primary : AppColors.neutral;
    final label = item.label ?? 'Profil';
    final svg = item.svgAsset;
    final Widget icon;
    if (item.isAvatar) {
      icon = UserAvatar(imageUrl: item.imageUrl, name: item.name, size: 24);
    } else if (svg != null) {
      icon = SvgPicture.asset(
        svg,
        width: 23,
        height: 23,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    } else {
      icon = Icon(
        active ? item.activeIcon ?? item.icon : item.icon,
        size: 23,
        color: center ? AppColors.textOnPrimary : color,
      );
    }
    return Semantics(
      button: true,
      selected: active,
      label: label,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: center ? 44 : (active ? 52 : 32),
                height: center ? 44 : 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: !center && active ? AppColors.pinkSoft : null,
                  gradient: center ? AppColors.brandGradient : null,
                  borderRadius: BorderRadius.circular(center ? 22 : 999),
                ),
                child: icon,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
