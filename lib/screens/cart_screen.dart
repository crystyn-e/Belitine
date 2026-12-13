import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import '../utils/app_motion.dart';
import 'checkout_screen.dart';
import 'product_detail_screen.dart';

class CartScreen extends StatefulWidget {
  final VoidCallback? onStartShopping;

  const CartScreen({super.key, this.onStartShopping});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color softBlueBg = Color(0xFFEFF6FF);
  static const Color bgWhite = Color(0xFFF3F4F6);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color favRed = Color(0xFFEF4444);
  static const Color stockReady = AppColors.primaryBlue;

  static const String _favKeyPrefix = 'belitine_favorite_product_ids_';

  List items = [];
  List recommendedProducts = [];
  double totalPrice = 0;
  bool isLoading = true;
  bool _isClearingCart = false;
  String _currentUserKey = 'guest';
  List<String> _favoriteIds = [];
  List<String> _selectedCartKeys = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  bool _hasText(dynamic val) {
    if (val == null) return false;
    return val.toString().trim().isNotEmpty;
  }

  bool _listHas(List<String>? list, String target) {
    if (list == null || target.isEmpty) return false;
    for (final item in list) {
      if (item == target) return true;
    }
    return false;
  }

  bool _isFavorite(String productId) {
    return _hasText(productId) && _listHas(_favoriteIds, productId);
  }

  bool _isItemSelected(String itemKey) {
    return _hasText(itemKey) && _listHas(_selectedCartKeys, itemKey);
  }

  int _parseStock(Map<String, dynamic> map) {
    final raw = map['stock'] ?? map['qty'] ?? map['quantity'];
    if (raw == null) return 1;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim()) ?? 0;
  }

  int _parseInt(dynamic val, {int fallback = 0}) {
    if (val == null) return fallback;
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val.toString().trim()) ?? fallback;
  }

  double _parseDouble(dynamic val) {
    if (val == null) return 0;
    if (val is num) return val.toDouble();
    final cleaned = val.toString().replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  String _cartItemKey(Map<String, dynamic> cart, int index) {
    final idStr = cart['id']?.toString().trim() ?? '';
    if (_hasText(idStr)) return 'cart_$idStr';
    final prod = _asStringMap(cart['product']);
    final prodId = prod['id']?.toString().trim() ?? '';
    if (_hasText(prodId)) return 'prod_${prodId}_$index';
    return 'idx_$index';
  }

  List<dynamic> get _selectedCartIds {
    final ids = <dynamic>[];
    for (int i = 0; i < items.length; i++) {
      final cart = _asStringMap(items[i]);
      if (!_isItemSelected(_cartItemKey(cart, i))) continue;
      if (cart['id'] != null) {
        ids.add(cart['id']);
      }
    }
    return ids;
  }

  bool get _hasSelectedItems {
    for (int i = 0; i < items.length; i++) {
      final cart = _asStringMap(items[i]);
      if (_isItemSelected(_cartItemKey(cart, i))) {
        return true;
      }
    }
    return false;
  }

  double get _selectedSubtotal {
    double sum = 0;
    for (int i = 0; i < items.length; i++) {
      final cart = _asStringMap(items[i]);
      if (!_isItemSelected(_cartItemKey(cart, i))) continue;
      final prod = _asStringMap(cart['product']);
      final price = _parseDouble(prod['price']);
      final qty = _parseInt(cart['qty'], fallback: 1);
      sum += price * qty;
    }
    return sum;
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
      final nextFavs = <String>[];
      for (final id in saved) {
        final s = id.toString();
        if (_hasText(s) && !_listHas(nextFavs, s)) {
          nextFavs.add(s);
        }
      }
      setState(() {
        _favoriteIds = nextFavs;
      });
    } catch (_) {}
  }

  Future<void> _toggleFavorite(String productId) async {
    if (!_hasText(productId)) return;
    final prefs = await SharedPreferences.getInstance();
    final nextFavs = List<String>.from(_favoriteIds);
    bool nowFav = false;
    if (_listHas(nextFavs, productId)) {
      nextFavs.remove(productId);
      nowFav = false;
    } else {
      nextFavs.add(productId);
      nowFav = true;
    }
    setState(() {
      _favoriteIds = nextFavs;
    });
    await prefs.setStringList(_activeFavPrefsKey, _favoriteIds);
    if (!mounted) return;
    AppHelper.showSnack(
      context,
      nowFav ? 'Ditambahkan ke Favorit' : 'Dihapus dari Favorit',
    );
  }

  Future<Map<String, dynamic>?> _safeGetProfile() async {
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

  Future<void> _loadData({bool showLoading = true}) async {
    if (showLoading) {
      setState(() => isLoading = true);
    }
    try {
      final profileFuture = _safeGetProfile();
      final results = await Future.wait<dynamic>([
        ApiService.getCart(),
        ApiService.getProducts(),
      ]);

      if (!mounted) return;

      final cartRes = results[0];
      final prodRes = results[1];
      final cartMap = cartRes is Map
          ? _asStringMap(cartRes)
          : <String, dynamic>{};
      final rawCartItems = cartMap['data'];

      setState(() {
        if (cartMap['status'] == true && rawCartItems is List) {
          items = rawCartItems;
          totalPrice = _parseDouble(cartMap['total_price']);

          final validKeys = <String>[];
          for (int i = 0; i < items.length; i++) {
            validKeys.add(_cartItemKey(_asStringMap(items[i]), i));
          }
          _selectedCartKeys = _selectedCartKeys
              .where((k) => _listHas(validKeys, k))
              .toList();
        } else {
          items = [];
          totalPrice = 0;
          _selectedCartKeys = [];
        }

        recommendedProducts = prodRes is List ? prodRes.take(4).toList() : [];
        isLoading = false;
      });

      final profileRes = await profileFuture;
      final rawUser = profileRes?['user'] ?? profileRes?['data'];
      final userMap = rawUser is Map ? _asStringMap(rawUser) : null;
      _currentUserKey = _buildUserKey(userMap);
      await _loadFavoritesForCurrentUser();
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _toggleItemSelection(String key) {
    if (!_hasText(key)) return;
    final nextSelected = List<String>.from(_selectedCartKeys);
    if (_listHas(nextSelected, key)) {
      nextSelected.remove(key);
    } else {
      nextSelected.add(key);
    }
    setState(() {
      _selectedCartKeys = nextSelected;
    });
  }

  Future<void> _updateQty(int index, int cartId, int newQty) async {
    if (index < 0 || index >= items.length) return;

    if (newQty <= 0) {
      await _removeSingleItem(
        cartId,
        _cartItemKey(_asStringMap(items[index]), index),
      );
      return;
    }

    final previousItems = List.from(items);
    final updatedItems = List.from(items);
    final currentMap = _asStringMap(updatedItems[index]);
    currentMap['qty'] = newQty;
    updatedItems[index] = currentMap;

    setState(() {
      items = updatedItems;
    });

    try {
      if (cartId >= 0) {
        await ApiService.updateCartQty(cartId, newQty);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        items = previousItems;
      });
      AppHelper.showSnack(context, 'Gagal mengubah jumlah: $e', isError: true);
    }
  }

  Future<void> _removeSingleItem(int cartId, String itemKey) async {
    try {
      if (cartId >= 0) {
        await ApiService.deleteCartItem(cartId);
      }
      final nextSelected = List<String>.from(_selectedCartKeys);
      nextSelected.remove(itemKey);
      if (!mounted) return;
      setState(() {
        _selectedCartKeys = nextSelected;
      });
      AppHelper.showSnack(context, 'Item dihapus dari keranjang');
      await _loadData(showLoading: false);
    } catch (e) {
      if (!mounted) return;
      AppHelper.showSnack(context, 'Gagal menghapus item: $e', isError: true);
    }
  }

  Future<void> _clearCartItems() async {
    if (_isClearingCart || items.isEmpty) return;

    final hasChecked = _hasSelectedItems;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          hasChecked ? 'Hapus Item Terpilih?' : 'Hapus Semua Item?',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: textDark,
          ),
        ),
        content: Text(
          hasChecked
              ? 'Produk yang dicentang di keranjang akan dihapus.'
              : 'Semua produk di keranjang belanjamu akan dihapus.',
          style: GoogleFonts.poppins(fontSize: 13.5, color: textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                color: textGrey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: favRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Hapus',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isClearingCart = true);
    try {
      final nextSelected = List<String>.from(_selectedCartKeys);
      for (int i = 0; i < items.length; i++) {
        final cart = _asStringMap(items[i]);
        final key = _cartItemKey(cart, i);
        if (hasChecked && !_isItemSelected(key)) continue;
        final cartId = _parseInt(cart['id'], fallback: -1);
        if (cartId >= 0) {
          await ApiService.deleteCartItem(cartId);
        }
        nextSelected.remove(key);
      }
      if (!mounted) return;
      setState(() {
        _selectedCartKeys = nextSelected;
        _isClearingCart = false;
      });
      AppHelper.showSnack(
        context,
        hasChecked ? 'Item terpilih dihapus' : 'Keranjang berhasil dikosongkan',
      );
      await _loadData(showLoading: false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isClearingCart = false);
      AppHelper.showSnack(context, 'Gagal menghapus item: $e', isError: true);
    }
  }

  Future<void> _handleAddToCart(
    Map<String, dynamic> prodMap, {
    int qty = 1,
  }) async {
    final stock = _parseStock(prodMap);
    if (stock <= 0) {
      if (!mounted) return;
      AppHelper.showSnack(
        context,
        'Stok ${prodMap['name'] ?? 'produk'} sedang habis',
        isError: true,
      );
      return;
    }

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
      if (ok) {
        await _loadData(showLoading: false);
      }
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
          isFavorite: _isFavorite(idStr),
          onToggleFavorite: () => _toggleFavorite(idStr),
        ),
      ),
    );
    if (mounted) {
      await _loadData(showLoading: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: Text(
          'Keranjang Saya',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textDark,
          ),
        ),
        centerTitle: true,
        actions: [
          if (!isLoading && items.isNotEmpty)
            IconButton(
              tooltip: _hasSelectedItems
                  ? 'Hapus Item Terpilih'
                  : 'Hapus Semua Item',
              onPressed: _isClearingCart ? null : _clearCartItems,
              icon: _isClearingCart
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primaryBlue,
                      ),
                    )
                  : const Icon(
                      Icons.delete_outline_rounded,
                      color: textDark,
                      size: 22,
                    ),
            ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : items.isEmpty
          ? _buildEmptyCartWithRecommendations()
          : _buildFilledCart(),
      bottomNavigationBar: items.isEmpty ? null : _buildCheckoutSection(),
    );
  }

  Widget _buildEmptyCartWithRecommendations() {
    return RefreshIndicator(
      onRefresh: () => _loadData(),
      color: primaryBlue,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            const SizedBox(height: 40),
            SizedBox(
              height: 150,
              width: 150,
              child: CustomPaint(painter: _EmptyCartPainter()),
            ),
            const SizedBox(height: 24),
            Text(
              'Wah, keranjang belanjamu masih kosong',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Yuk, telusuri promo menarik dari BeliTine!',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 13, color: textGrey),
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: widget.onStartShopping,
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryBlue,
                side: const BorderSide(color: primaryBlue, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
              ),
              child: Text(
                'Belanja Sekarang',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(height: 48),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Expanded(child: Divider(color: Color(0xFFE2E8F0))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Kamu Mungkin Juga Suka',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                  ),
                  const Expanded(child: Divider(color: Color(0xFFE2E8F0))),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (recommendedProducts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: recommendedProducts.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.58,
                  ),
                  itemBuilder: (context, index) {
                    return AppAnimatedItem(
                      index: index,
                      child: _buildRecommendationCard(
                        recommendedProducts[index],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildFilledCart() {
    return RefreshIndicator(
      onRefresh: () => _loadData(showLoading: false),
      color: primaryBlue,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final cart = _asStringMap(items[index]);
          final itemKey = _cartItemKey(cart, index);
          final isChecked = _isItemSelected(itemKey);
          final prod = _asStringMap(cart['product']);
          final shop = _asStringMap(prod['shop']);
          final shopName = _hasText(shop['shop_name'])
              ? shop['shop_name'].toString()
              : 'Toko BeliTine';
          final imgUrl = ApiService.imageUrl(prod['image']?.toString());
          final cartId = _parseInt(cart['id'], fallback: -1);
          final qty = _parseInt(cart['qty'], fallback: 1);
          final unitPrice = _parseDouble(prod['price']);
          final lineTotal = unitPrice * qty;

          return AppAnimatedItem(
            index: index,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isChecked
                      ? primaryBlue.withValues(alpha: 0.5)
                      : const Color(0xFFE2E8F0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 12, 12, 12),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => _toggleItemSelection(itemKey),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: isChecked ? primaryBlue : Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isChecked
                                      ? primaryBlue
                                      : const Color(0xFFCBD5E1),
                                  width: 1.8,
                                ),
                              ),
                              child: isChecked
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 15,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            imgUrl,
                            width: 66,
                            height: 66,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 66,
                              height: 66,
                              color: softBlueBg,
                              child: const Icon(
                                Icons.image_rounded,
                                color: primaryBlue,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 22),
                                child: Text(
                                  prod['name']?.toString() ?? 'Produk',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: textDark,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                shopName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: textGrey,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                AppHelper.formatRupiah(lineTotal),
                                style: GoogleFonts.poppins(
                                  color: primaryBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildQtyBtn(
                                icon: Icons.remove_rounded,
                                onTap: () => _updateQty(index, cartId, qty - 1),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  '$qty',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: textDark,
                                  ),
                                ),
                              ),
                              _buildQtyBtn(
                                icon: Icons.add_rounded,
                                filled: true,
                                onTap: () => _updateQty(index, cartId, qty + 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: InkWell(
                      onTap: () => _removeSingleItem(cartId, itemKey),
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: textGrey,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCheckoutSection() {
    final hasSelected = _hasSelectedItems;
    final subtotal = hasSelected ? _selectedSubtotal : 0.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSummaryRow(
              label: 'Subtotal Produk',
              value: hasSelected ? AppHelper.formatRupiah(subtotal) : '-',
            ),
            const SizedBox(height: 6),
            _buildSummaryRow(
              label: 'Ongkos Kirim',
              value: hasSelected ? 'Dihitung di Checkout' : '-',
              valueColor: textGrey,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: Color(0xFFE2E8F0)),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Estimasi Subtotal',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textDark,
                  ),
                ),
                Text(
                  hasSelected ? AppHelper.formatRupiah(subtotal) : '-',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: hasSelected ? primaryBlue : textGrey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: !hasSelected
                    ? () => AppHelper.showSnack(
                        context,
                        'Pilih produk terlebih dahulu sebelum checkout',
                        isError: true,
                      )
                    : () async {
                        final checkoutCompleted = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CheckoutScreen(
                              subtotal: subtotal,
                              selectedCartIds: _selectedCartIds,
                            ),
                          ),
                        );
                        if (!mounted) return;
                        if (checkoutCompleted == true) {
                          AppHelper.showSnack(
                            context,
                            'Pesanan Berhasil Dibuat!',
                          );
                        }
                        await _loadData(showLoading: false);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: hasSelected
                      ? primaryBlue
                      : const Color(0xFF94A3B8),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Lanjut ke Checkout',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: textGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            color: valueColor ?? textDark,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildRecommendationCard(dynamic product) {
    final map = _asStringMap(product);
    final idStr = map['id']?.toString() ?? '';
    final isFav = _isFavorite(idStr);
    final name = map['name']?.toString() ?? 'Produk';
    final description = _hasText(map['description'])
        ? map['description'].toString().trim()
        : 'Produk pilihan berkualitas di BeliTine';
    final imgUrl = ApiService.imageUrl(map['image']?.toString());
    final stock = _parseStock(map);
    final isOutOfStock = stock <= 0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _openProductDetail(map),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isOutOfStock
                  ? favRed.withValues(alpha: 0.25)
                  : const Color(0xFFF1F5F9),
            ),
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
                      child: Opacity(
                        opacity: isOutOfStock ? 0.72 : 1.0,
                        child: Image.network(
                          imgUrl,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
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
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isOutOfStock
                              ? favRed.withValues(alpha: 0.92)
                              : Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isOutOfStock ? 'Habis' : 'Stok $stock',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isOutOfStock ? Colors.white : stockReady,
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
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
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
                    const SizedBox(height: 2),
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
                    const SizedBox(height: 5),
                    Text(
                      isOutOfStock ? 'Stok Habis' : 'Tersedia: $stock',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isOutOfStock ? favRed : stockReady,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppHelper.formatRupiah(map['price']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isOutOfStock ? textGrey : primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: isOutOfStock
                              ? () => AppHelper.showSnack(
                                  context,
                                  'Stok barang ini sedang habis',
                                  isError: true,
                                )
                              : () => _handleAddToCart(map),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isOutOfStock
                                  ? textGrey.withValues(alpha: 0.12)
                                  : primaryBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              isOutOfStock
                                  ? Icons.remove_shopping_cart_rounded
                                  : Icons.add_shopping_cart_rounded,
                              size: 16,
                              color: isOutOfStock ? textGrey : primaryBlue,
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

  Widget _buildQtyBtn({
    required IconData icon,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: filled ? softBlueBg : bgWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: filled
                ? primaryBlue.withValues(alpha: 0.3)
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Icon(icon, size: 15, color: filled ? primaryBlue : textDark),
      ),
    );
  }
}

class _EmptyCartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final primaryBlue = const Color(0xFF2563EB);
    final orangeColor = const Color(0xFFF59E0B);

    final linePaint = Paint()
      ..color = orangeColor.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(w * 0.8, h * 0.2),
      Offset(w * 0.9, h * 0.1),
      linePaint,
    );
    canvas.drawLine(
      Offset(w * 0.85, h * 0.35),
      Offset(w * 0.98, h * 0.3),
      linePaint,
    );

    final cartPaint = Paint()
      ..color = primaryBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cartPath = Path()
      ..moveTo(w * 0.1, h * 0.4)
      ..lineTo(w * 0.2, h * 0.4)
      ..lineTo(w * 0.35, h * 0.75)
      ..lineTo(w * 0.8, h * 0.75)
      ..lineTo(w * 0.9, h * 0.45)
      ..lineTo(w * 0.25, h * 0.45);

    canvas.drawPath(cartPath, cartPaint);

    final wheelPaint = Paint()..color = orangeColor;
    canvas.drawCircle(Offset(w * 0.4, h * 0.85), 6, wheelPaint);
    canvas.drawCircle(Offset(w * 0.75, h * 0.85), 6, wheelPaint);

    final boxPaint = Paint()..color = primaryBlue;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.4, h * 0.3, w * 0.3, h * 0.35),
        const Radius.circular(8),
      ),
      boxPaint,
    );

    final handlePaint = Paint()
      ..color = orangeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final handlePath = Path()
      ..moveTo(w * 0.45, h * 0.3)
      ..quadraticBezierTo(w * 0.55, h * 0.15, w * 0.65, h * 0.3);
    canvas.drawPath(handlePath, handlePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
