import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import 'main_nav.dart';
import 'admin/admin_dashboard_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  bool isLoading = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool rememberMe = true;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _forgotEmailCtrl = TextEditingController();

  // Palet Warna Biru Modern BeliTine
  static const Color mainBlue = AppColors.primaryBlue;
  static const Color darkBlue = AppColors.primaryBlue;
  static const Color softBlueBg = Color(0xFFEFF6FF);

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _phoneCtrl.dispose();
    _forgotEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _showForgotPasswordDialog() async {
    _forgotEmailCtrl.text = _emailCtrl.text.trim();

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool isSubmitting = false;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              final email = _forgotEmailCtrl.text.trim();
              if (email.isEmpty ||
                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                AppHelper.showSnack(
                  context,
                  'Masukkan email yang valid',
                  isError: true,
                );
                return;
              }

              setDialogState(() => isSubmitting = true);
              final res = await ApiService.forgotPassword(email);
              if (!dialogContext.mounted) return;

              setDialogState(() => isSubmitting = false);
              if (res is Map && res['status'] == true) {
                Navigator.pop(dialogContext);
                if (!mounted) return;
                AppHelper.showSnack(
                  context,
                  res['message']?.toString() ??
                      'Tautan reset kata sandi telah dikirim.',
                );
              } else if (mounted) {
                AppHelper.showSnack(
                  context,
                  res is Map
                      ? (res['message']?.toString() ??
                            'Gagal mengirim tautan reset kata sandi.')
                      : 'Gagal mengirim tautan reset kata sandi.',
                  isError: true,
                );
              }
            }

            return Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 20,
              ),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 380),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE8EDF5)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.12),
                      blurRadius: 28,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: softBlueBg,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.lock_reset_rounded,
                            color: mainBlue,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Lupa Kata Sandi?',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'Kami kirim tautan reset ke email akunmu.',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  height: 1.35,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 17),
                    TextField(
                      controller: _forgotEmailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      autofocus: true,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: const Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: 'nama@email.com',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: const Color(0xFF94A3B8),
                        ),
                        prefixIcon: const Icon(
                          Icons.mail_outline_rounded,
                          size: 19,
                          color: Color(0xFF64748B),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: const BorderSide(
                            color: mainBlue,
                            width: 1.4,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => isSubmitting ? null : submit(),
                    ),
                    const SizedBox(height: 15),
                    Row(
                      children: [
                        TextButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.pop(dialogContext),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF64748B),
                            minimumSize: const Size(68, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Batal',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: isSubmitting ? null : submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: mainBlue,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    'Kirim Tautan',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future _submit() async {
    if (_emailCtrl.text.trim().isEmpty || _passwordCtrl.text.isEmpty) {
      AppHelper.showSnack(
        context,
        'Email dan kata sandi wajib diisi',
        isError: true,
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      dynamic res;
      if (isLogin) {
        res = await ApiService.login(
          _emailCtrl.text.trim(),
          _passwordCtrl.text,
        );

        if (!mounted) return;
        if (res is Map && res['status'] == true) {
          AppHelper.showSnack(context, 'Selamat datang di BeliTine!');

          final role = await ApiService.getRole();
          if (!mounted) return;

          final roleStr = role.toLowerCase().trim();

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (_) => roleStr == 'admin'
                  ? const AdminDashboardScreen()
                  : const MainNav(),
            ),
            (route) => false,
          );
        } else {
          AppHelper.showSnack(
            context,
            (res is Map && res['message'] != null)
                ? res['message'].toString()
                : 'Gagal memproses akun',
            isError: true,
          );
        }
      } else {
        if (_nameCtrl.text.trim().isEmpty ||
            _phoneCtrl.text.trim().isEmpty ||
            _confirmPasswordCtrl.text.isEmpty) {
          AppHelper.showSnack(
            context,
            'Mohon lengkapi seluruh data pendaftaran',
            isError: true,
          );
          setState(() => isLoading = false);
          return;
        }

        if (_passwordCtrl.text != _confirmPasswordCtrl.text) {
          AppHelper.showSnack(
            context,
            'Konfirmasi kata sandi tidak cocok',
            isError: true,
          );
          setState(() => isLoading = false);
          return;
        }

        final registeredEmail = _emailCtrl.text.trim();
        res = await ApiService.register(
          name: _nameCtrl.text.trim(),
          email: registeredEmail,
          password: _passwordCtrl.text,
          passwordConfirmation: _confirmPasswordCtrl.text,
          phone: _phoneCtrl.text.trim(),
          address: '',
        );

        if (!mounted) return;
        if (res is Map && res['status'] == true) {
          // Pastikan tidak langsung login otomatis sebelum user login di form login
          await ApiService.removeToken();
          await ApiService.removeRole();

          if (!mounted) return;
          setState(() {
            isLogin = true;
            _nameCtrl.clear();
            _phoneCtrl.clear();
            _emailCtrl.text = registeredEmail;
            _passwordCtrl.clear();
            _confirmPasswordCtrl.clear();
          });

          AppHelper.showSnack(
            context,
            'Akun berhasil dibuat! Silakan login terlebih dahulu.',
          );
        } else {
          AppHelper.showSnack(
            context,
            (res is Map && res['message'] != null)
                ? res['message'].toString()
                : 'Gagal memproses akun',
            isError: true,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          'Koneksi ke server terputus: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  InputDecoration _underlineInput({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        color: const Color(0xFF94A3B8),
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Icon(icon, color: mainBlue, size: 22),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 36),
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      enabledBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: mainBlue, width: 2.0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 520;

    return Scaffold(
      backgroundColor: isWide ? softBlueBg : AppHelper.backgroundColor,
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: isWide ? 24 : 0,
            horizontal: isWide ? 16 : 0,
          ),
          child: Container(
            width: isWide ? 410 : double.infinity,
            constraints: BoxConstraints(
              minHeight: isWide ? 740 : MediaQuery.of(context).size.height,
            ),
            decoration: BoxDecoration(
              color: isWide ? Colors.white : AppHelper.backgroundColor,
              borderRadius: isWide
                  ? BorderRadius.circular(34)
                  : BorderRadius.zero,
              boxShadow: isWide
                  ? [
                      BoxShadow(
                        color: darkBlue.withValues(alpha: 0.14),
                        blurRadius: 32,
                        offset: const Offset(0, 14),
                      ),
                    ]
                  : [],
            ),
            child: ClipRRect(
              borderRadius: isWide
                  ? BorderRadius.circular(34)
                  : BorderRadius.zero,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Header Lengkungan Biru Modern
                  SizedBox(
                    height: isLogin ? 265 : 195,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _BlueWaveHeaderPainter(isCompact: !isLogin),
                    ),
                  ),

                  // 2. Logo Two-Tone (b + belitine)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              height: 36,
                              width: 32,
                              child: CustomPaint(
                                painter: _BeliTineMarkPainter(
                                  leftColor: const Color(0xFF0F172A),
                                  rightColor: mainBlue,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            RichText(
                              text: TextSpan(
                                style: GoogleFonts.poppins(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                ),
                                children: const [
                                  TextSpan(
                                    text: 'beli',
                                    style: TextStyle(color: Color(0xFF0F172A)),
                                  ),
                                  TextSpan(
                                    text: 'tine',
                                    style: TextStyle(color: mainBlue),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isLogin
                              ? 'Masuk ke akun belanjamu'
                              : 'Daftar akun belanja baru',
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // 3. Form Input Underline
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 34),
                    child: Column(
                      children: [
                        if (!isLogin) ...[
                          TextField(
                            controller: _nameCtrl,
                            decoration: _underlineInput(
                              hint: 'Nama Lengkap',
                              icon: Icons.person_outline_rounded,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _underlineInput(
                            hint: 'Email',
                            icon: Icons.mail_outline_rounded,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: obscurePassword,
                          decoration: _underlineInput(
                            hint: 'Kata Sandi',
                            icon: Icons.lock_outline_rounded,
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: const Color(0xFF94A3B8),
                                size: 20,
                              ),
                              onPressed: () => setState(
                                () => obscurePassword = !obscurePassword,
                              ),
                            ),
                          ),
                        ),
                        if (!isLogin) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _confirmPasswordCtrl,
                            obscureText: obscureConfirmPassword,
                            decoration: _underlineInput(
                              hint: 'Konfirmasi Kata Sandi',
                              icon: Icons.lock_reset_rounded,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscureConfirmPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: const Color(0xFF94A3B8),
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                  () => obscureConfirmPassword =
                                      !obscureConfirmPassword,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: _underlineInput(
                              hint: 'Nomor WhatsApp',
                              icon: Icons.phone_android_outlined,
                            ),
                          ),
                        ],

                        const SizedBox(height: 16),

                        if (isLogin)
                          Column(
                            children: [
                              GestureDetector(
                                onTap: () =>
                                    setState(() => rememberMe = !rememberMe),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: Checkbox(
                                        value: rememberMe,
                                        activeColor: mainBlue,
                                        side: const BorderSide(
                                          color: Color(0xFF94A3B8),
                                          width: 1.4,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        onChanged: (val) => setState(
                                          () => rememberMe = val ?? true,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Tetap masuk',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        color: const Color(0xFF475569),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              GestureDetector(
                                onTap: _showForgotPasswordDialog,
                                child: Text(
                                  'Lupa kata sandi?',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    color: mainBlue,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline,
                                    decorationColor: mainBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),

                        const SizedBox(height: 24),

                        // 4. Tombol Masuk / Daftar Biru Modern
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF2563EB), mainBlue],
                              ),
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: [
                                BoxShadow(
                                  color: mainBlue.withValues(alpha: 0.28),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: isLoading ? null : _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(28),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          isLogin ? 'MASUK' : 'DAFTAR',
                                          style: GoogleFonts.poppins(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.4,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 19,
                                          color: Colors.white,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isLogin
                                  ? 'Belum punya akun? '
                                  : 'Sudah punya akun? ',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() => isLogin = !isLogin),
                              child: Text(
                                isLogin ? 'Daftar Sekarang' : 'Masuk di sini',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: mainBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                      ],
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
}

/// CustomPainter untuk Logo Geometris 'b' Belah Dua
class _BeliTineMarkPainter extends CustomPainter {
  final Color leftColor;
  final Color rightColor;
  _BeliTineMarkPainter({required this.leftColor, required this.rightColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final leftPaint = Paint()..color = leftColor;
    final rightPaint = Paint()..color = rightColor;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w * 0.34, h),
        const Radius.circular(3),
      ),
      leftPaint,
    );

    final arcRect = Rect.fromLTWH(w * 0.10, h * 0.30, w * 0.88, h * 0.70);
    final outerArc = Path()
      ..moveTo(w * 0.44, h * 0.30)
      ..arcTo(arcRect, -1.57, 3.14, false)
      ..lineTo(w * 0.44, h * 0.80)
      ..arcTo(
        Rect.fromLTWH(w * 0.28, h * 0.48, w * 0.44, h * 0.34),
        1.57,
        -3.14,
        false,
      )
      ..close();
    canvas.drawPath(outerArc, rightPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// CustomPainter Lengkungan Biru Modern + Elemen Tas & Bentuk Geometris
class _BlueWaveHeaderPainter extends CustomPainter {
  final bool isCompact;
  _BlueWaveHeaderPainter({this.isCompact = false});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final wavePath = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.24)
      ..cubicTo(w * 0.72, h * 0.62, w * 0.26, h * 0.62, 0, h * 0.94)
      ..close();

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryBlue,
          AppColors.primaryBlue,
          AppColors.primaryBlue,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(wavePath, bgPaint);

    // Paduan bentuk dekoratif di header
    final circleDecor = Paint()..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawCircle(Offset(w * 0.18, h * 0.22), 54, circleDecor);
    canvas.drawCircle(Offset(w * 0.84, h * 0.16), 36, circleDecor);

    if (isCompact) return;

    final centerX = w * 0.50;
    final groundY = h * 0.74;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, groundY + 4),
        width: 190,
        height: 13,
      ),
      Paint()..color = const Color(0xFFDBEAFE),
    );

    // Tas belanja utama biru muda & biru royal
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX - 34, groundY - 82, 68, 82),
        const Radius.circular(12),
      ),
      Paint()..color = const Color(0xFF2563EB),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX - 24, groundY - 72, 48, 62),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFF60A5FA),
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(centerX, groundY - 82),
        width: 28,
        height: 26,
      ),
      3.14,
      3.14,
      false,
      Paint()
        ..color = const Color(0xFF1D4ED8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );

    // Badge lingkaran putih centang di tengah tas
    canvas.drawCircle(
      Offset(centerX, groundY - 40),
      15,
      Paint()..color = Colors.white,
    );
    final checkPath = Path()
      ..moveTo(centerX - 6, groundY - 40)
      ..lineTo(centerX - 1, groundY - 35)
      ..lineTo(centerX + 7, groundY - 45);
    canvas.drawPath(
      checkPath,
      Paint()
        ..color = AppColors.primaryBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
