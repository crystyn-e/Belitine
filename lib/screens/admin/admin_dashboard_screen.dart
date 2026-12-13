import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/helpers.dart';
import '../../utils/app_motion.dart';
import '../auth_screen.dart';
import 'admin_categories_tab.dart';
import 'admin_shops_tab.dart';
import 'admin_orders_tab.dart';
import 'admin_users_tab.dart';
import 'admin_support_tab.dart';
import 'admin_theme.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _currentTab = 0;

  bool _isLoadingStats = true;
  Map<String, dynamic> _stats = {
    'commission': 0,
    'total_sales': 0,
    'total_shops': 0,
    'total_orders': 0,
    'total_users': 0,
    'pending_orders': 0,
  };

  static const Color primaryBlue = AdminColors.primaryBlue;
  static const Color darkBlue = AdminColors.primaryBlue;
  static const Color inactiveGrey = Color(0xFF94A3B8);
  static const Color softBlueBg = AdminColors.softBlue;
  static const Color bgWhite = AdminColors.pageBackground;
  static const Color textDark = AdminColors.ink;
  static const Color textGrey = AdminColors.muted;

  static const List<IconData> _icons = [
    Icons.dashboard_rounded,
    Icons.storefront_rounded,
    Icons.receipt_long_rounded,
    Icons.sentiment_satisfied_alt_rounded,
    Icons.support_agent_rounded,
  ];
  static const List<String> _tabTitles = [
    'Dashboard',
    'Kategori',
    'Toko',
    'Pesanan',
    'Pengguna',
    'Bantuan',
  ];
  static const List<int> _navigationTabs = [0, 2, 3, 4, 5];
  static const List<String> _navigationTitles = [
    'Beranda',
    'Toko',
    'Pesanan',
    'Pengguna',
    'Bantuan',
  ];

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  double _toDouble(dynamic val) {
    if (val == null) return 0;
    if (val is num) return val.toDouble();
    final cleaned = val
        .toString()
        .replaceAll(RegExp(r'[^0-9.,-]'), '')
        .replaceAll(',', '.');
    return double.tryParse(cleaned) ?? 0;
  }

  Future _fetchStats() async {
    setState(() => _isLoadingStats = true);
    final res = await ApiService.getAdminStats();

    Map<String, dynamic> nextStats = Map<String, dynamic>.from(_stats);
    String? errorMessage;

    if (res is Map && res['status'] == true && res['data'] is Map) {
      nextStats = Map<String, dynamic>.from(res['data']);
    } else if (res is Map && res['status'] != true) {
      errorMessage = res['message']?.toString() ?? 'Gagal memuat statistik';
    }

    final rawCommission = _toDouble(
      nextStats['commission'] ??
          nextStats['total_commission'] ??
          nextStats['earnings'],
    );
    double totalSalesFromDb = _toDouble(
      nextStats['total_sales'] ??
          nextStats['sales_total'] ??
          nextStats['revenue'],
    );
    int paidOrdersCount = 0;

    if (rawCommission <= 0 || totalSalesFromDb <= 0) {
      try {
        final ordersRes = await ApiService.getAdminOrders();
        final ordersList = ordersRes is Map && ordersRes['data'] is List
            ? ordersRes['data'] as List
            : (ordersRes is List ? ordersRes : const []);

        double calculatedPaidSales = 0;
        for (final ord in ordersList) {
          if (ord is! Map) continue;
          final payStatus = (ord['payment_status'] ?? '')
              .toString()
              .toLowerCase();
          final orderStatus = (ord['order_status'] ?? '')
              .toString()
              .toLowerCase();
          final isPaidOrDone =
              payStatus == 'paid' ||
              payStatus == 'settlement' ||
              payStatus == 'success' ||
              orderStatus == 'completed' ||
              orderStatus == 'shipped' ||
              orderStatus == 'packed';

          if (isPaidOrDone && orderStatus != 'cancelled') {
            paidOrdersCount++;
            final totalPaid = _toDouble(
              ord['total_price'] ?? ord['total'] ?? ord['subtotal'],
            );
            final shippingCost = _toDouble(ord['shipping_cost']);
            final productAmountPaid = totalPaid - shippingCost;
            calculatedPaidSales += productAmountPaid > 0
                ? productAmountPaid
                : 0;
          }
        }

        if (totalSalesFromDb <= 0) {
          totalSalesFromDb = calculatedPaidSales;
        }
      } catch (_) {}
    }

    final finalEarnings = rawCommission > 0
        ? rawCommission
        : (totalSalesFromDb > 0 ? totalSalesFromDb * 0.05 : 0.0);

    nextStats['commission'] = finalEarnings;
    nextStats['total_sales'] = totalSalesFromDb;
    if (paidOrdersCount > 0 && _toDouble(nextStats['total_orders']) <= 0) {
      nextStats['total_orders'] = paidOrdersCount;
    }

    if (!mounted) return;
    setState(() {
      _stats = nextStats;
      _isLoadingStats = false;
    });

    if (errorMessage != null) {
      AppHelper.showSnack(context, errorMessage, isError: true);
    }
  }

  String _getSafeNumber(String key) {
    final val = _stats[key];
    if (val == null) return '0';
    if (val is int) return val.toString();
    if (val is double) return val.toInt().toString();
    return num.tryParse(val.toString())?.toInt().toString() ?? '0';
  }

  Future _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Keluar dari Admin?',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textDark,
          ),
        ),
        content: Text(
          'Anda yakin ingin mengakhiri sesi admin?',
          style: GoogleFonts.poppins(color: textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Batal', style: GoogleFonts.poppins(color: textGrey)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Keluar',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    await ApiService.logout();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedNavigationTab = _navigationTabs.indexOf(_currentTab);
    final activeNavigationTab = selectedNavigationTab < 0
        ? 0
        : selectedNavigationTab;

    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: primaryBlue,
          onPrimary: Colors.white,
          secondary: primaryBlue,
          surface: Colors.white,
        ),
      ),
      child: Scaffold(
        backgroundColor: bgWhite,
        extendBody: true,
        appBar: AppBar(
          backgroundColor: bgWhite,
          surfaceTintColor: bgWhite,
          elevation: 0,
          toolbarHeight: 76,
          automaticallyImplyLeading: false,
          titleSpacing: _currentTab == 0 ? 20 : 12,
          leadingWidth: _currentTab == 1 ? 48 : 0,
          leading: _currentTab == 1
              ? IconButton(
                  onPressed: () => setState(() => _currentTab = 0),
                  tooltip: 'Kembali ke dashboard',
                  icon: const Icon(Icons.arrow_back_rounded),
                  color: textDark,
                )
              : null,
          title: _currentTab == 0
              ? Row(
                  children: [
                    SizedBox(
                      height: 30,
                      width: 28,
                      child: CustomPaint(
                        painter: _BeliTineMarkPainter(
                          leftColor: textDark,
                          rightColor: primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RichText(
                      text: TextSpan(
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                        ),
                        children: const [
                          TextSpan(
                            text: 'beli',
                            style: TextStyle(color: textDark),
                          ),
                          TextSpan(
                            text: 'tine',
                            style: TextStyle(color: primaryBlue),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _tabTitles[_currentTab],
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: textDark,
                      ),
                    ),
                    Text(
                      const [
                        'Ringkasan aktivitas',
                        'Kelola kategori produk',
                        'Semua toko terdaftar',
                        'Pantau pesanan masuk',
                        'Akun pengguna terdaftar',
                        'Kelola tiket bantuan pelanggan',
                      ][_currentTab],
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: textGrey,
                      ),
                    ),
                  ],
                ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, size: 20),
              tooltip: 'Refresh Data',
              style: IconButton.styleFrom(
                foregroundColor: primaryBlue,
                backgroundColor: Colors.white,
                fixedSize: const Size(40, 40),
              ),
              onPressed: () {
                _fetchStats();
                setState(() {});
              },
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: IconButton(
                onPressed: _logout,
                tooltip: 'Keluar dari Admin',
                style: IconButton.styleFrom(
                  foregroundColor: AdminColors.danger,
                  backgroundColor: AdminColors.dangerBackground,
                  fixedSize: const Size(40, 40),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
              ),
            ),
          ],
        ),
        body: IndexedStack(
          index: _currentTab,
          children: [
            AppTabTransition(
              active: _currentTab == 0,
              child: TickerMode(
                enabled: _currentTab == 0,
                child: _buildOverviewTab(),
              ),
            ),
            AppTabTransition(
              active: _currentTab == 1,
              child: TickerMode(
                enabled: _currentTab == 1,
                child: const AdminCategoriesTab(),
              ),
            ),
            AppTabTransition(
              active: _currentTab == 2,
              child: TickerMode(
                enabled: _currentTab == 2,
                child: const AdminShopsTab(),
              ),
            ),
            AppTabTransition(
              active: _currentTab == 3,
              child: TickerMode(
                enabled: _currentTab == 3,
                child: const AdminOrdersTab(),
              ),
            ),
            AppTabTransition(
              active: _currentTab == 4,
              child: TickerMode(
                enabled: _currentTab == 4,
                child: const AdminUsersTab(),
              ),
            ),
            AppTabTransition(
              active: _currentTab == 5,
              child: TickerMode(
                enabled: _currentTab == 5,
                child: const AdminSupportTab(),
              ),
            ),
          ],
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

                  // Perbaikan matematika: Lebar dibagi rata murni tanpa padding ganda
                  final slotWidth = totalWidth / itemCount;
                  final activeCenterX = slotWidth * (activeNavigationTab + 0.5);

                  return TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: activeCenterX),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutBack,
                    builder: (context, animatedX, _) {
                      const double barHeight = 60.0;
                      const double bubbleSize = 48.0;
                      const double bubbleTop = 0.0;

                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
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
                                  color: AdminColors.line.withValues(
                                    alpha: 0.65,
                                  ),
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
                                  colors: [
                                    AdminColors.primaryBlue,
                                    AdminColors.primaryBlue,
                                  ],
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
                                  _icons[activeNavigationTab],
                                  key: ValueKey<int>(_currentTab),
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: barHeight,
                            child: Row(
                              children: List.generate(itemCount, (index) {
                                final isSelected = activeNavigationTab == index;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () {
                                      final targetTab = _navigationTabs[index];
                                      setState(() => _currentTab = targetTab);
                                      if (targetTab == 0 && !_isLoadingStats) {
                                        _fetchStats();
                                      }
                                    },
                                    behavior: HitTestBehavior.opaque,
                                    child: Semantics(
                                      button: true,
                                      selected: isSelected,
                                      label: _navigationTitles[index],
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
      ),
    );
  }

  Widget _buildOverviewTab() {
    if (_isLoadingStats) {
      return const Center(child: CircularProgressIndicator(color: primaryBlue));
    }

    final totalSales = _toDouble(_stats['total_sales']);

    return RefreshIndicator(
      onRefresh: _fetchStats,
      color: primaryBlue,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppAnimatedItem(
              index: 0,
              child: AppShimmer(
                child: Container(
                  width: double.infinity,
                  height: 176,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AdminColors.primaryBlue,
                        AdminColors.primaryBlue,
                        AdminColors.primaryBlue,
                      ],
                      begin: Alignment.centerLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: primaryBlue.withValues(alpha: 0.24),
                        blurRadius: 34,
                        offset: const Offset(0, 18),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          right: 90,
                          top: -30,
                          child: AppFloating(
                            child: Container(
                              width: 90,
                              height: 90,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: -60,
                          bottom: -70,
                          child: AppFloating(
                            child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 2,
                          bottom: 0,
                          child: SizedBox(
                            width: 150,
                            height: 158,
                            child: AppFloating(
                              child: Image.asset(
                                'assets/images/hero_girl_basket.png',
                                fit: BoxFit.contain,
                                alignment: Alignment.bottomRight,
                                errorBuilder: (_, _, _) => Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.savings_rounded,
                                    color: Colors.white,
                                    size: 64,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 14,
                          right: 14,
                          child: AppPulseRing(
                            color: Colors.white,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Komisi 5%',
                                style: GoogleFonts.poppins(
                                  color: darkBlue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 128, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              Text(
                                'Halo, Admin!',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.4,
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Penghasilan',
                                style: GoogleFonts.poppins(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppHelper.formatRupiah(_stats['commission']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                totalSales > 0
                                    ? 'Penjualan toko: ${AppHelper.formatRupiah(totalSales)}'
                                    : '5% dari penjualan toko terbayar',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  color: Colors.white.withValues(alpha: 0.80),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppAnimatedItem(
                    index: 1,
                    child: _buildStatCard(
                      icon: Icons.storefront_rounded,
                      title: 'Total Toko',
                      value: _getSafeNumber('total_shops'),
                      onTap: () => setState(() => _currentTab = 2),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppAnimatedItem(
                    index: 2,
                    child: _buildStatCard(
                      icon: Icons.shopping_bag_rounded,
                      title: 'Pesanan Sukses',
                      value: _getSafeNumber('total_orders'),
                      onTap: () => setState(() => _currentTab = 3),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppAnimatedItem(
                    index: 3,
                    child: _buildStatCard(
                      icon: Icons.sentiment_satisfied_alt_rounded,
                      title: 'Total Pengguna',
                      value: _getSafeNumber('total_users'),
                      onTap: () => setState(() => _currentTab = 4),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppAnimatedItem(
                    index: 4,
                    child: _buildStatCard(
                      icon: Icons.schedule_rounded,
                      title: 'Pesanan Pending',
                      value: _getSafeNumber('pending_orders'),
                      onTap: () => setState(() => _currentTab = 3),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Pintasan',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: textDark,
              ),
            ),
            const SizedBox(height: 10),
            AppAnimatedItem(
              index: 4,
              child: _buildShortcutCard(
                icon: Icons.category_rounded,
                title: 'Kelola Kategori',
                subtitle: 'Atur kategori produk',
                onTap: () => setState(() => _currentTab = 1),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Perlu perhatian',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: textDark,
              ),
            ),
            const SizedBox(height: 10),
            AppAnimatedItem(
              index: 5,
              child: _buildShortcutCard(
                icon: Icons.receipt_long_rounded,
                title: 'Pesanan pending',
                subtitle:
                    '${_getSafeNumber('pending_orders')} pesanan untuk ditinjau',
                onTap: () => setState(() => _currentTab = 3),
                iconColor: AdminColors.warning,
                iconBackground: AdminColors.warningBackground,
              ),
            ),
            const SizedBox(height: 110),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: AdminColors.cardDecoration.copyWith(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: softBlueBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: primaryBlue, size: 22),
              ),
              const SizedBox(height: 16),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: textDark,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: textGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShortcutCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color iconColor = primaryBlue,
    Color iconBackground = softBlueBg,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AdminColors.cardDecoration,
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.poppins(fontSize: 11, color: textGrey),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: textGrey),
            ],
          ),
        ),
      ),
    );
  }
}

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
