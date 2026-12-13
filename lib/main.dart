import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui/material_ui.dart' as material_ui;
import 'package:google_fonts/google_fonts.dart';
import 'services/api_service.dart';
import 'screens/auth_screen.dart';
import 'screens/main_nav.dart';
import 'utils/helpers.dart';
import 'utils/app_motion.dart';

void main() {
  runApp(const BeliTineApp());
}

class BeliTineApp extends StatelessWidget {
  const BeliTineApp({super.key});

  @override
  Widget build(BuildContext context) {
    final poppinsTextTheme = GoogleFonts.poppinsTextTheme();
    final baseTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryBlue),
      scaffoldBackgroundColor: AppColors.pageBackground,
      useMaterial3: true,
    );

    return MaterialApp(
      title: 'BeliTine',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        textTheme: material_ui.TextTheme(
          displayLarge: poppinsTextTheme.displayLarge,
          displayMedium: poppinsTextTheme.displayMedium,
          displaySmall: poppinsTextTheme.displaySmall,
          headlineLarge: poppinsTextTheme.headlineLarge,
          headlineMedium: poppinsTextTheme.headlineMedium,
          headlineSmall: poppinsTextTheme.headlineSmall,
          titleLarge: poppinsTextTheme.titleLarge,
          titleMedium: poppinsTextTheme.titleMedium,
          titleSmall: poppinsTextTheme.titleSmall,
          bodyLarge: poppinsTextTheme.bodyLarge,
          bodyMedium: poppinsTextTheme.bodyMedium,
          bodySmall: poppinsTextTheme.bodySmall,
          labelLarge: poppinsTextTheme.labelLarge,
          labelMedium: poppinsTextTheme.labelMedium,
          labelSmall: poppinsTextTheme.labelSmall,
        ),
        splashFactory: InkRipple.splashFactory,
        pageTransitionsTheme: PageTransitionsTheme(
          builders: {
            for (final platform in TargetPlatform.values)
              platform: const AppPageTransitionsBuilder(),
          },
        ),
      ),
      home: const SplashCheck(),
    );
  }
}

class SplashCheck extends StatefulWidget {
  const SplashCheck({super.key});

  @override
  State<SplashCheck> createState() => _SplashCheckState();
}

class _SplashCheckState extends State<SplashCheck>
    with SingleTickerProviderStateMixin {
  static const Color kLogoBlue = AppColors.primaryBlue;
  static const Color kBlueDeep = AppColors.primaryBlue;
  static const Color kBluePrimary = AppColors.primaryBlue;
  static const Color kBlueSky = AppColors.primaryBlue;

  late final AnimationController _pulseCtrl;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _timer = Timer(const Duration(milliseconds: 400), _startSmoothTransition);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _startSmoothTransition() async {
    Widget destination = const AuthScreen();
    try {
      final token = await ApiService.getToken();
      if (token != null && token.toString().isNotEmpty) {
        destination = const MainNav();
      }
    } catch (_) {
      destination = const AuthScreen();
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      _SeamlessSplashToAuthRoute(
        page: destination,
        isAuthTarget: destination is AuthScreen,
      ),
    );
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
            colors: [kBlueDeep, kBluePrimary, kLogoBlue, kBlueSky],
            stops: [0.0, 0.36, 0.72, 1.0],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _SplashWaveBackdropPainter()),
            ),
            SafeArea(
              child: Center(
                child: AnimatedBuilder(
                  animation: _pulseCtrl,
                  builder: (context, child) {
                    final scale = 0.985 + (_pulseCtrl.value * 0.025);
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: const Hero(
                    tag: 'belitine_splash_to_login_logo',
                    child: _SplashWhiteLogo(),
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

/// Transisi mulus: latar biru menyusut menjadi gelombang atas halaman login
/// sambil logo berubah dari putih menjadi warna asli dan form login muncul halus.
class _SeamlessSplashToAuthRoute extends PageRouteBuilder {
  final Widget page;
  final bool isAuthTarget;

  _SeamlessSplashToAuthRoute({required this.page, required this.isAuthTarget})
    : super(
        transitionDuration: const Duration(milliseconds: 920),
        reverseTransitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeInOutCubic,
          );

          if (!isAuthTarget) {
            return FadeTransition(opacity: curved, child: child);
          }

          return Stack(
            children: [
              // Latar halaman login di bawah
              Positioned.fill(
                child: Opacity(
                  opacity: curved.value.clamp(0.0, 1.0),
                  child: Container(color: AppColors.pageBackground),
                ),
              ),

              // Latar biru yang bertransformasi dari layar penuh ke potongan gelombang atas
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _MorphingBlueHeaderPainter(progress: curved.value),
                  ),
                ),
              ),

              // Konten halaman login (form & elemen lain) muncul bertahap tanpa patah-patah
              Positioned.fill(
                child: FadeTransition(
                  opacity: CurvedAnimation(
                    parent: animation,
                    curve: const Interval(0.28, 1.0, curve: Curves.easeOut),
                  ),
                  child: SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 0.06),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: const Interval(
                              0.28,
                              1.0,
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                        ),
                    child: child,
                  ),
                ),
              ),
            ],
          );
        },
      );
}

class _MorphingBlueHeaderPainter extends CustomPainter {
  final double progress;

  _MorphingBlueHeaderPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Saat progress = 0: menutupi penuh layar (h)
    // Saat progress = 1: menyusut menjadi potongan gelombang atas seperti di form login
    final targetBottom = h * 0.34;
    final bottomLeftY = h + ((targetBottom - h) * progress);
    final bottomRightY = h + (((h * 0.08) - h) * progress);

    final ctrl1X = w * 0.28;
    final ctrl1Y = h + (((h * 0.23) - h) * progress);
    final ctrl2X = w * 0.72;
    final ctrl2Y = h + (((h * 0.22) - h) * progress);

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, bottomRightY)
      ..cubicTo(ctrl2X, ctrl2Y, ctrl1X, ctrl1Y, 0, bottomLeftY)
      ..close();

    final shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        AppColors.primaryBlue,
        AppColors.primaryBlue,
        AppColors.primaryBlue,
        AppColors.primaryBlue,
      ],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(path, Paint()..shader = shader);

    // Lingkaran dekoratif halus di sudut atas (serasi dengan referensi login)
    final decorAlpha = (0.12 * (1.0 - (progress * 0.35))).clamp(0.0, 0.2);
    canvas.drawCircle(
      Offset(w * 0.14, h * 0.10),
      64,
      Paint()..color = Colors.white.withValues(alpha: decorAlpha),
    );
    canvas.drawCircle(
      Offset(w * 0.88, h * 0.06),
      54,
      Paint()..color = Colors.white.withValues(alpha: decorAlpha),
    );
  }

  @override
  bool shouldRepaint(covariant _MorphingBlueHeaderPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _SplashWhiteLogo extends StatelessWidget {
  const _SplashWhiteLogo();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            height: 38,
            width: 34,
            child: CustomPaint(
              painter: _SplashMarkPainter(
                leftColor: Colors.white,
                rightColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            'belitine',
            style: GoogleFonts.poppins(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashWaveBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.14, size.height * 0.16),
      115,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.82),
      140,
      Paint()..color = AppColors.primaryBlue.withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SplashMarkPainter extends CustomPainter {
  final Color leftColor;
  final Color rightColor;

  _SplashMarkPainter({required this.leftColor, required this.rightColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w * 0.34, h),
        const Radius.circular(3),
      ),
      Paint()..color = leftColor,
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
    canvas.drawPath(outerArc, Paint()..color = rightColor);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
