import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import '../utils/app_motion.dart';
import 'product_detail_screen.dart';
import 'wishlist_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenCart;
  final VoidCallback? onOpenShop;

  const HomeScreen({super.key, this.onOpenCart, this.onOpenShop});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color darkBlue = AppColors.primaryBlue;
  static const Color bgWhite = Color(0xFFF3F4F6);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color favRed = Color(0xFFEF4444);

  static const String _favKeyPrefix = 'belitine_favorite_product_ids_';

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isLoading = true;
  int? _selectedCategoryId;
  String _searchQuery = '';
  String _userName = '';
  String _currentUserKey = 'guest';

  List<dynamic> _categories = [];
  List<dynamic> _products = [];
  final Set<String> _favoriteIds = {};

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _hasText(dynamic val) {
    if (val == null) return false;
    return val.toString().trim().isNotEmpty;
  }

  Map<String, dynamic> _asStringMap(dynamic value) {
    final result = <String, dynamic>{};
    if (value is Map) {
      value.forEach((k, v) {
        result[k.toString()] = v;
      });
    }
    return result;
  }

  String _buildUserKey(Map<String, dynamic>? userMap) {
    if (userMap == null) return 'guest';
    final rawId = userMap['id']?.toString().trim() ?? '';
    if (_hasText(rawId)) return 'id_$rawId';
    final rawEmail = userMap['email']?.toString().trim().toLowerCase() ?? '';
    if (_hasText(rawEmail)) return 'email_$rawEmail';
    return 'guest';
  }

  String get _activeFavPrefsKey => '$_favKeyPrefix$_currentUserKey';

  Future<void> _loadFavoritesForCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_activeFavPrefsKey) ?? [];
      if (!mounted) return;
      setState(() {
        _favoriteIds.clear();
        for (final id in saved) {
          if (_hasText(id)) {
            _favoriteIds.add(id.toString());
          }
        }
      });
    } catch (_) {}
  }

  Future<void> _toggleFavorite(String productId) async {
    if (!_hasText(productId)) return;
    final int? id = int.tryParse(productId);
    if (id == null) return;
    final prefs = await SharedPreferences.getInstance();
    bool nowFav = false;
    final bool wasFavorite = _favoriteIds.contains(productId);
    final res = wasFavorite
        ? await ApiService.removeWishlist(id)
        : await ApiService.addWishlist(id);
    final ok = res is Map && res['status'] == true;
    if (!ok) {
      if (!mounted) return;
      AppHelper.showSnack(
        context,
        res is Map
            ? res['message']?.toString() ?? 'Gagal memperbarui favorit'
            : 'Gagal memperbarui favorit',
        isError: true,
      );
      return;
    }
    setState(() {
      if (_favoriteIds.contains(productId)) {
        _favoriteIds.remove(productId);
        nowFav = false;
      } else {
        _favoriteIds.add(productId);
        nowFav = true;
      }
    });
    await prefs.setStringList(_activeFavPrefsKey, _favoriteIds.toList());
    if (!mounted) return;
    AppHelper.showSnack(
      context,
      nowFav ? 'Ditambahkan ke Favorit' : 'Dihapus dari Favorit',
    );
  }

  Future _safeGetProfile() async {
    try {
      final token = await ApiService.getToken();
      if (!_hasText(token)) return null;
      final res = await ApiService.getProfile();
      if (res is Map) return _asStringMap(res);
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final Future<dynamic> categoriesFuture = ApiService.getCategories();
      final Future<dynamic> productsFuture = ApiService.getProducts(
        search: _hasText(_searchQuery) ? _searchQuery : null,
        categoryId: _selectedCategoryId,
      );
      final profileFuture = _safeGetProfile();
      final cachedNameFuture = ApiService.getSavedUserName();
      final cachedName = await cachedNameFuture;
      if (mounted && _hasText(cachedName)) {
        setState(() => _userName = cachedName!.trim());
      }

      final results = await Future.wait<dynamic>([
        categoriesFuture,
        productsFuture,
      ]);

      if (!mounted) return;
      setState(() {
        _categories = results[0] is List ? results[0] as List : [];
        _products = results[1] is List ? results[1] as List : [];
        _isLoading = false;
      });

      final profileRes = await profileFuture;
      final rawUser = profileRes?['user'] ?? profileRes?['data'];
      final userMap = rawUser is Map ? _asStringMap(rawUser) : null;
      final resolvedUserKey = _buildUserKey(userMap);

      if (!mounted) return;
      setState(() {
        _currentUserKey = resolvedUserKey;
        _userName = userMap != null && _hasText(userMap['name'])
            ? userMap['name'].toString().trim()
            : (cachedName?.trim() ?? '');
      });
      await _loadFavoritesForCurrentUser();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchFilteredProducts() async {
    setState(() => _isLoading = true);
    try {
      final prods = await ApiService.getProducts(
        search: _hasText(_searchQuery) ? _searchQuery : null,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      setState(() {
        _products = prods is List ? prods : [];
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleAddToCart(dynamic product, {int qty = 1}) async {
    if (product is! Map) return;
    final prodMap = _asStringMap(product);
    final productId = int.tryParse(prodMap['id']?.toString() ?? '');
    if (productId == null) return;

    try {
      final res = await ApiService.addToCart(productId, qty);
      if (!mounted) return;
      final ok = res is Map && (res['status'] == true || res['data'] != null);
      final msg = ok
          ? '${prodMap['name'] ?? 'Produk'} ditambahkan ke keranjang'
          : (res is Map && _hasText(res['message'])
                ? res['message'].toString()
                : 'Gagal menambah ke keranjang');
      AppHelper.showSnack(context, msg, isError: !ok);
    } catch (e) {
      if (!mounted) return;
      AppHelper.showSnack(context, 'Error keranjang: $e', isError: true);
    }
  }

  Future<void> _openProductDetail(Map<String, dynamic> prodMap) async {
    final idStr = prodMap['id']?.toString() ?? '';
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: prodMap,
          isFavorite: _hasText(idStr) && _favoriteIds.contains(idStr),
          onToggleFavorite: () => _toggleFavorite(idStr),
        ),
      ),
    );
    if (mounted) {
      await _loadFavoritesForCurrentUser();
    }
  }

  void _scrollToCatalog() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      430,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  String? _assetForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('pria')) {
      return 'assets/images/cat_fashion_pria.jpg';
    }
    if (lower.contains('wanita')) {
      return 'assets/images/cat_fashion_wanita.jpg';
    }
    if (lower.contains('baju') ||
        lower.contains('fashion') ||
        lower.contains('pakaian')) {
      return 'assets/images/cat_fashion_wanita.jpg';
    }
    if (lower.contains('makan') ||
        lower.contains('minum') ||
        lower.contains('food') ||
        lower.contains('kuliner')) {
      return 'assets/images/cat_makanan_minuman.jpg';
    }
    if (lower.contains('rumah') || lower.contains('home')) {
      return 'assets/images/cat_perlengkapan_rumah.jpg';
    }
    if (lower.contains('sehat') ||
        lower.contains('cantik') ||
        lower.contains('kecantikan') ||
        lower.contains('kesehatan') ||
        lower.contains('obat')) {
      return 'assets/images/cat_kesehatan_kecantikan.jpg';
    }
    if (lower.contains('hobi') ||
        lower.contains('olahraga') ||
        lower.contains('sport')) {
      return 'assets/images/cat_hobi_olahraga.jpg';
    }
    if (lower.contains('elektronik') || lower.contains('gadget')) {
      return 'assets/images/cat_elektronik.jpg';
    }
    return null;
  }

  IconData _fallbackIconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('elektronik') || lower.contains('gadget')) {
      return Icons.devices_rounded;
    }
    if (lower.contains('makanan') ||
        lower.contains('food') ||
        lower.contains('kuliner')) {
      return Icons.fastfood_rounded;
    }
    if (lower.contains('baju') ||
        lower.contains('fashion') ||
        lower.contains('pakaian')) {
      return Icons.checkroom_rounded;
    }
    if (lower.contains('rumah') || lower.contains('home')) {
      return Icons.chair_rounded;
    }
    if (lower.contains('kesehatan') || lower.contains('obat')) {
      return Icons.medical_services_rounded;
    }
    return Icons.grid_view_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 800;

    return Scaffold(
      backgroundColor: bgWhite,
      body: Center(
        child: Container(
          constraints: BoxConstraints(maxWidth: isWide ? 500 : double.infinity),
          child: RefreshIndicator(
            color: primaryBlue,
            onRefresh: _loadInitialData,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverToBoxAdapter(child: _buildHeader()),
                SliverToBoxAdapter(child: _buildSearchBar()),
                SliverToBoxAdapter(child: _buildGreetingBanner()),
                SliverToBoxAdapter(child: _buildCategorySection()),
                SliverToBoxAdapter(child: _buildSellerStrip()),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Rekomendasi Pilihan',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: textDark,
                          ),
                        ),
                        Row(
                          children: [
                            if (_selectedCategoryId != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: InkWell(
                                  onTap: () {
                                    setState(() => _selectedCategoryId = null);
                                    _fetchFilteredProducts();
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: primaryBlue.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Reset',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: primaryBlue,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Text(
                              '${_products.length} Produk',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textGrey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isLoading)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(color: primaryBlue),
                      ),
                    ),
                  )
                else if (_products.isEmpty)
                  SliverToBoxAdapter(child: _buildEmptyProductState())
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 16,
                            crossAxisSpacing: 16,
                            childAspectRatio: 0.62,
                          ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => AppAnimatedItem(
                          index: index,
                          child: _buildProductCard(_products[index]),
                        ),
                        childCount: _products.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.only(top: 50, bottom: 10, left: 20, right: 20),
      color: bgWhite,
      child: Row(
        children: [
          SizedBox(
            height: 36,
            width: 32,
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
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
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
          const Spacer(),
          GestureDetector(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WishlistScreen()),
              );
              if (mounted) {
                await _loadFavoritesForCurrentUser();
              }
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.favorite_border_rounded,
                    color: textDark,
                    size: 22,
                  ),
                  if (_favoriteIds.isNotEmpty)
                    Positioned(
                      top: 9,
                      right: 9,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: favRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onSubmitted: (val) {
            _searchQuery = val.trim();
            _fetchFilteredProducts();
          },
          style: GoogleFonts.poppins(fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Cari produk impianmu...',
            hintStyle: GoogleFonts.poppins(color: textGrey, fontSize: 13),
            prefixIcon: const Icon(Icons.search_rounded, color: primaryBlue),
            suffixIcon: _hasText(_searchQuery)
                ? IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: textGrey,
                    ),
                    onPressed: () {
                      _searchController.clear();
                      _searchQuery = '';
                      _fetchFilteredProducts();
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildGreetingBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Container(
        height: 184,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFF0F172A),
              AppColors.primaryBlue,
              AppColors.primaryBlue,
              AppColors.primaryBlue,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: primaryBlue.withValues(alpha: 0.24),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Ornamen dekoratif latar belakang yang minimalis dan teredam
              Positioned(
                right: -30,
                top: -30,
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Positioned(
                left: -20,
                bottom: -20,
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.02),
                    shape: BoxShape.circle,
                  ),
                ),
              ),

              // Karakter perempuan dewasa yang mendorong troli
              // Diposisikan menapak di kanan bawah, sebagian keluar untuk kesan 3D yang megah
              Positioned(
                right: -12,
                bottom: -15,
                child: SizedBox(
                  width: 170,
                  height: 170,
                  child: Image.asset(
                    'assets/images/hero_girl_basket.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(
                      Icons.shopping_cart_outlined,
                      size: 64,
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                ),
              ),

              // Blok Konten Utama
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 150, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Halo, $_userName!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Mau cari apa hari ini? Temukan berbagai barang favoritmu di BeliTine.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),

                    // Tombol Aksi "Belanja Sekarang" yang Simpel dan Elegan
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: _scrollToCatalog,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Mulai Belanja',
                                style: GoogleFonts.poppins(
                                  color: darkBlue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: darkBlue,
                                size: 12,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySection() {
    if (_categories.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Kategori',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textDark,
                ),
              ),
              InkWell(
                onTap: () {
                  setState(() => _selectedCategoryId = null);
                  _fetchFilteredProducts();
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    'Lihat Semua',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: primaryBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 108,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final map = _asStringMap(_categories[index]);
              final catId = int.tryParse(map['id']?.toString() ?? '');
              final name = map['name']?.toString() ?? 'Kategori';
              final isSelected = catId != null && _selectedCategoryId == catId;
              final assetPath = _assetForCategory(name);

              return AppAnimatedItem(
                index: index,
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedCategoryId = isSelected ? null : catId;
                    });
                    _fetchFilteredProducts();
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    width: 74,
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isSelected
                                  ? primaryBlue
                                  : const Color(0xFFE2E8F0),
                              width: isSelected ? 2 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: isSelected
                                    ? primaryBlue.withValues(alpha: 0.16)
                                    : Colors.black.withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: assetPath != null
                                ? Image.asset(
                                    assetPath,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Icon(
                                      _fallbackIconForCategory(name),
                                      color: primaryBlue,
                                      size: 28,
                                    ),
                                  )
                                : Icon(
                                    _fallbackIconForCategory(name),
                                    color: primaryBlue,
                                    size: 28,
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected ? primaryBlue : textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSellerStrip() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Material(
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: widget.onOpenShop,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryBlue, AppColors.primaryBlue],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Punya produk? Buka toko di BeliTine & mulai jualan',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(dynamic product) {
    final map = _asStringMap(product);
    final idStr = map['id']?.toString() ?? '';
    final isFav = _hasText(idStr) && _favoriteIds.contains(idStr);
    final name = map['name']?.toString() ?? 'Produk';
    final description = _hasText(map['description'])
        ? map['description'].toString().trim()
        : 'Produk pilihan berkualitas di BeliTine';
    final imgUrl = ApiService.imageUrl(map['image']?.toString());

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _openProductDetail(map),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1F5F9)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      child: Image.network(
                        imgUrl,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          color: bgWhite,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.image_rounded,
                            color: textGrey,
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _toggleFavorite(idStr),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(
                              isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 17,
                              color: isFav ? favRed : textGrey,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: textGrey,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppHelper.formatRupiah(map['price']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => _handleAddToCart(map),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: primaryBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.add_shopping_cart_rounded,
                              size: 16,
                              color: primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyProductState() {
    return Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: primaryBlue.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inventory_2_rounded,
              size: 50,
              color: primaryBlue,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada produk tersedia',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Nantikan produk menarik dari penjual BeliTine segera!',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontSize: 13, color: textGrey),
          ),
        ],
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
