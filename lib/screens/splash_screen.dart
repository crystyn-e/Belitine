import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import 'auth_screen.dart';
import 'main_nav.dart';
import 'admin/admin_dashboard_screen.dart';
import '../utils/helpers.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Color kBlueDeep = AppColors.primaryBlue;
  static const Color kBluePrimary = AppColors.primaryBlue;
  static const Color kBlueRoyal = AppColors.primaryBlue;
  static const Color kBlueSky = AppColors.primaryBlue;

  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic);
    _scaleAnim = Tween<double>(
      begin: 0.86,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutBack));

    _animCtrl.forward();

    _timer = Timer(const Duration(milliseconds: 2000), () async {
      if (!mounted) return;

      final token = await ApiService.getToken();
      final role = await ApiService.getRole();

      if (!mounted) return;

      // Casting yang aman untuk role
      final roleStr = role.toString().toLowerCase().trim() ?? 'user';
      final hasToken = token != null && token.toString().isNotEmpty;

      Widget next;
      if (hasToken) {
        if (roleStr == 'admin') {
          next = const AdminDashboardScreen();
        } else {
          next = const MainNav();
        }
      } else {
        next = const AuthScreen();
      }

      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (_, _, _) => next,
          transitionsBuilder: (_, animation, _, child) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeInOut,
              ),
              child: child,
            );
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kBluePrimary, kBluePrimary, kBlueRoyal, kBlueSky],
            stops: [0.0, 0.38, 0.72, 1.0],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _SplashShapesPainter()),
            ),
            SafeArea(
              child: Center(
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: ScaleTransition(
                    scale: _scaleAnim,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 20,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            boxShadow: [
                              BoxShadow(
                                color: kBlueDeep.withValues(alpha: 0.22),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 34,
                                height: 38,
                                // PAKAI CLASS YANG BARU: _BeliTineMarkPainter
                                child: CustomPaint(
                                  painter: _BeliTineMarkPainter(
                                    leftColor: kBlueDeep,
                                    rightColor: kBlueRoyal,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              RichText(
                                text: TextSpan(
                                  style: GoogleFonts.poppins(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.9,
                                  ),
                                  children: const [
                                    TextSpan(
                                      text: 'beli',
                                      style: TextStyle(color: kBlueDeep),
                                    ),
                                    TextSpan(
                                      text: 'tine',
                                      style: TextStyle(color: kBlueRoyal),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Belanja mudah, buka toko makin cepat',
                          style: GoogleFonts.poppins(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashShapesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height * 0.16),
      110,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );

    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.82),
      135,
      Paint()..color = AppColors.primaryBlue.withValues(alpha: 0.22),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.62, size.height * 0.18, 120, 44),
        const Radius.circular(22),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-20, size.height * 0.74, 130, 42),
        const Radius.circular(21),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// CustomPainter untuk Logo Geometris 'b' Belah Dua (DISALIN KE SINI)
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
