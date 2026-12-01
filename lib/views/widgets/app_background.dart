import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Kanvas bersama untuk tab utama.
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.background,
    child: SizedBox.expand(child: child),
  );
}
