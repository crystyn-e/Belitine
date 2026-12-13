import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class AppColors {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color softBlue = Color(0xFFEFF6FF);
  static const Color pageBackground = Color(0xFFF3F4F6);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
}

class AppHelper {
  // Palet Warna BeliTine (Biru Modern)
  static const Color primaryColor = AppColors.primaryBlue;
  static const Color primaryDarkColor = AppColors.primaryBlue;
  static const Color accentSageColor = AppColors.primaryBlue;
  static const Color softMintSurface = AppColors.pageBackground;
  static const Color backgroundColor = AppColors.pageBackground;

  // Warna Error tetap merah agar jelas
  static const Color errorColor = Color(0xFFEF4444);

  static String formatRupiah(dynamic number) {
    final value = double.tryParse(number.toString()) ?? 0;
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(value);
  }

  static void showSnack(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    // Tentukan warna berdasarkan status
    final bgColor = isError ? errorColor : primaryColor;

    // Ikon menyesuaikan status
    final iconData = isError
        ? Icons.error_outline_rounded
        : Icons.check_circle_outline_rounded;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            // Ikon dengan background lingkaran transparan
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(iconData, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16), // Sudut membulat
        ),
        // HANYA gunakan margin, JANGAN gunakan width bersamaan dengan margin
        margin: const EdgeInsets.all(16),
        elevation: 6,
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
