import 'package:material_ui/material_ui.dart';
import '../../utils/helpers.dart';

class AdminColors {
  static const Color pageBackground = AppColors.pageBackground;
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = AppColors.ink;
  static const Color muted = AppColors.muted;
  static const Color line = AppColors.border;
  static const Color primaryBlue = AppColors.primaryBlue;
  static const Color softBlue = AppColors.softBlue;
  static const Color warning = Color(0xFFD9780A);
  static const Color warningBackground = Color(0xFFFFF1DC);
  static const Color danger = Color(0xFFE5384A);
  static const Color dangerBackground = Color(0xFFFFEBEE);

  static const BoxDecoration cardDecoration = BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.all(Radius.circular(20)),
    border: Border.fromBorderSide(BorderSide(color: line)),
    boxShadow: [
      BoxShadow(color: Color(0x0A0F172A), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(
        color: Color(0x140F172A),
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
    ],
  );
}
