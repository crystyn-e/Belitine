import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import 'home_screen.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'admin/admin_dashboard_screen.dart';
import '../utils/helpers.dart';

class MainNav extends StatefulWidget {
  const MainNav({super.key});

  @override
  State<MainNav> createState() => _MainNavState();
}

class _MainNavState extends State<MainNav> {
  int _selectedIndex = 0;
  Set<int>? _visitedIndexesCache;
  bool _isCheckingRole = true;

  Set<int> get _visitedIndexes => _visitedIndexesCache ??= {0};

  static const Color primaryBlue = AppColors.primaryBlue;
  static const Color deepBlue = AppColors.primaryBlue;
  static const Color inactiveGrey = Color(0xFF94A3B8);
  static const Color pageBg = AppColors.pageBackground;

  static const List<IconData> _icons = [
    Icons.home_rounded,
    Icons.shopping_cart_rounded,
    Icons.receipt_long_rounded,
    Icons.person_rounded,
  ];

  // _pages TIDAK const karena HomeScreen butuh callback
  late final List<Widget> _pages = [
    HomeScreen(
      onOpenCart: () => _selectTab(1),
      onOpenShop: () => _selectTab(3),
    ),
    CartScreen(onStartShopping: () => _selectTab(0)),
    const OrdersScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _checkRole();
  }

  Future<void> _checkRole() async {
    final role = await ApiService.getRole();
    final roleStr = role.toLowerCase().trim();

    if (!mounted) return;

    if (roleStr == 'admin') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
      );
    } else {
      setState(() => _isCheckingRole = false);
    }
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _visitedIndexes.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingRole) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: primaryBlue)),
      );
    }

    return Scaffold(
      backgroundColor: pageBg,
      extendBody: true,
      body: IndexedStack(
        index: _selectedIndex,
        children: List<Widget>.generate(
          _pages.length,
          (index) => _visitedIndexes.contains(index)
              ? _pages[index]
              : const SizedBox.shrink(),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 20, bottom: 20),
          child: SizedBox(
            height: 84,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalWidth = constraints.maxWidth;
                final itemCount = _icons.length;

                // Padding horizontal agar ikon tidak mepet ujung bar
                const horizontalPad = 16.0;
                final innerWidth = totalWidth - (horizontalPad * 2);
                final slotWidth = innerWidth / itemCount;

                // Posisi tengah dari masing-masing ikon
                final activeCenterX =
                    horizontalPad + (slotWidth * (_selectedIndex + 0.5));

                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: activeCenterX),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutBack, // Sedikit efek memantul
                  builder: (context, animatedX, _) {
                    const double barHeight = 60.0;
                    const double bubbleSize = 48.0;
                    const double bubbleTop = 0.0;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 1. Bar kapsul putih
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: barHeight,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(
                                color: const Color(
                                  0xFFE2E8F0,
                                ).withValues(alpha: 0.65),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 22,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // 2. Bola Biru Melayang
                        Positioned(
                          left: animatedX - (bubbleSize / 2),
                          top: bubbleTop,
                          width: bubbleSize,
                          height: bubbleSize,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [AppColors.primaryBlue, deepBlue],
                              ),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: primaryBlue.withValues(alpha: 0.38),
                                  blurRadius: 20,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              reverseDuration: const Duration(
                                milliseconds: 180,
                              ),
                              transitionBuilder: (child, anim) =>
                                  ScaleTransition(
                                    scale: CurvedAnimation(
                                      parent: anim,
                                      curve: Curves.easeOutBack,
                                    ),
                                    child: child,
                                  ),
                              child: Icon(
                                _icons[_selectedIndex],
                                key: ValueKey<int>(_selectedIndex),
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                          ),
                        ),

                        // 3. Ikon Non-Aktif
                        Positioned(
                          left: horizontalPad,
                          right: horizontalPad,
                          bottom: 0,
                          height: barHeight,
                          child: Row(
                            children: List.generate(itemCount, (index) {
                              final isSelected = _selectedIndex == index;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => _selectTab(index),
                                  behavior: HitTestBehavior.opaque,
                                  child: Center(
                                    child: AnimatedOpacity(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      opacity: isSelected ? 0.0 : 1.0,
                                      child: AnimatedScale(
                                        scale: isSelected ? 0.6 : 1.0,
                                        duration: const Duration(
                                          milliseconds: 200,
                                        ),
                                        child: Icon(
                                          _icons[index],
                                          size: 24,
                                          color: inactiveGrey,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
