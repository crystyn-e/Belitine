import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';

class ProductDetailScreen extends StatefulWidget {
  final dynamic product;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color darkBlue = AppColors.primaryBlue;
  static const Color softBlueBg = Color(0xFFEFF6FF);
  static const Color promoBlueBg = Color(0xFFDBEAFE);
  static const Color bgWhite = Color(0xFFF3F4F6);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color favRed = Color(0xFFEF4444);

  final PageController _galleryController = PageController();

  int qty = 1;
  int _currentSlide = 0;
  int _remainingSeconds = 3599;
  bool isAdding = false;
  bool isLoadingRecs = true;
  late bool _isFav;
  var galleryUrls = [];
  var recommendedProducts = [];
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _isFav = widget.isFavorite;
    _buildGallery();
    _startCountdown();
    _loadRecommendations();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _galleryController.dispose();
    super.dispose();
  }

  static void _forEachItem(dynamic raw, void Function(dynamic item) onItem) {
    if (raw == null) return;
    try {
      for (final item in raw) {
        onItem(item);
      }
    } catch (_) {}
  }

  static String _safeStr(dynamic val, {String fallback = ''}) {
    if (val == null) return fallback;
    if (val is String) return val;
    if (val is num || val is bool) return '$val';
    return fallback;
  }

  static double _safeDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    final cleaned = _safeStr(val).replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0.0;
  }

  static int _safeInt(dynamic val, {int fallback = 0}) {
    if (val == null) return fallback;
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(_safeStr(val).trim()) ?? fallback;
  }

  static Map<dynamic, dynamic> _asMap(dynamic raw) {
    if (raw is Map) return raw;
    return <dynamic, dynamic>{};
  }

  static String _firstNonEmpty(
    dynamic rawMap,
    var keys, {
    String fallback = '',
  }) {
    final m = _asMap(rawMap);
    var result = fallback;
    var found = false;
    _forEachItem(keys, (k) {
      if (found) return;
      final candidate = _safeStr(m[k]).trim();
      if (candidate.isNotEmpty) {
        result = candidate;
        found = true;
      }
    });
    return result;
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        } else {
          _remainingSeconds = 3599;
        }
      });
    });
  }

  String _formatSoldBadge(int sold) {
    if (sold >= 1000) {
      final k = sold / 1000;
      final label = k >= 10
          ? '${k.toStringAsFixed(0)}RB+'
          : '${k.toStringAsFixed(1)}RB+';
      return '$label Terjual';
    }
    return '$sold Terjual';
  }

  void _addImageCandidate(var list, dynamic raw) {
    final s = _safeStr(raw).trim();
    if (s.isEmpty) return;
    final resolved = ApiService.imageUrl(s);
    if (resolved.isEmpty) return;
    var exists = false;
    _forEachItem(list, (existing) {
      if (_safeStr(existing) == resolved) exists = true;
    });
    if (!exists) {
      list.add(resolved);
    }
  }

  void _buildGallery() {
    final p = _asMap(widget.product);
    final urls = [];

    _addImageCandidate(urls, p['image']);
    _addImageCandidate(urls, p['image_url']);
    _addImageCandidate(urls, p['thumbnail']);

    _forEachItem(p['images'], (item) {
      if (item is Map) {
        _addImageCandidate(
          urls,
          item['image'] ?? item['url'] ?? item['image_url'],
        );
      } else {
        _addImageCandidate(urls, item);
      }
    });

    _forEachItem(p['variants'], (item) {
      final vMap = _asMap(item);
      _addImageCandidate(
        urls,
        vMap['image'] ?? vMap['image_url'] ?? vMap['thumbnail'],
      );
    });

    setState(() {
      galleryUrls = urls;
      _currentSlide = 0;
    });
  }

  Future<void> _loadRecommendations() async {
    if (mounted) setState(() => isLoadingRecs = true);
    try {
      final raw = await ApiService.getProducts();
      final currentId = _safeStr(_asMap(widget.product)['id']).trim();
      final items = [];

      void tryAdd(dynamic item) {
        if (item is! Map) return;
        final itemId = _safeStr(item['id']).trim();
        if (currentId.isNotEmpty && itemId == currentId) return;
        items.add(item);
      }

      _forEachItem(raw, tryAdd);
      if (items.isEmpty && raw is Map) {
        for (final key in ['data', 'products', 'items']) {
          _forEachItem(raw[key], tryAdd);
          if (items.isNotEmpty) break;
        }
      }

      if (mounted) {
        setState(() {
          recommendedProducts = items;
          isLoadingRecs = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoadingRecs = false);
    }
  }

  Future<void> _addToCart() async {
    if (isAdding) return;
    final p = _asMap(widget.product);
    final int? productId = int.tryParse(_safeStr(p['id']));
    if (productId == null) {
      AppHelper.showSnack(context, 'ID produk tidak valid', isError: true);
      return;
    }

    setState(() => isAdding = true);
    try {
      final res = await ApiService.addToCart(productId, qty);
      if (!mounted) return;
      final bool ok =
          res is Map && (res['status'] == true || res['data'] != null);
      if (ok) {
        AppHelper.showSnack(context, 'Produk masuk ke keranjang!');
      } else {
        AppHelper.showSnack(
          context,
          (res is Map && res['message'] != null)
              ? _safeStr(res['message'], fallback: 'Gagal menambahkan')
              : 'Gagal menambahkan',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        AppHelper.showSnack(context, 'Error: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => isAdding = false);
    }
  }

  void _handleFavoriteTap() {
    setState(() => _isFav = !_isFav);
    widget.onToggleFavorite?.call();
  }

  void _selectSlide(int index) {
    if (index < 0 || index >= galleryUrls.length) return;
    setState(() => _currentSlide = index);
    if (_galleryController.hasClients) {
      _galleryController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _buildCountdownBox(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: textDark,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        value,
        style: GoogleFonts.poppins(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildGallerySection(bool isAvailable) {
    final totalSlides = galleryUrls.isEmpty ? 1 : galleryUrls.length;
    final safeIndex = _currentSlide.clamp(0, totalSlides - 1);

    final thumbWidgets = <Widget>[];
    if (galleryUrls.isNotEmpty) {
      for (var i = 0; i < galleryUrls.length; i++) {
        final url = _safeStr(galleryUrls[i]);
        final selected = i == safeIndex;
        thumbWidgets.add(
          GestureDetector(
            onTap: () => _selectSlide(i),
            child: Container(
              width: 54,
              height: 54,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? primaryBlue : cardBorder,
                  width: selected ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.image_outlined,
                    size: 18,
                    color: textGrey,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 340,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _galleryController,
                  itemCount: totalSlides,
                  onPageChanged: (idx) => setState(() => _currentSlide = idx),
                  itemBuilder: (context, idx) {
                    final url = galleryUrls.isEmpty
                        ? ''
                        : _safeStr(galleryUrls[idx]);
                    return Container(
                      color: bgWhite,
                      alignment: Alignment.center,
                      child: url.isEmpty
                          ? const Icon(
                              Icons.image_rounded,
                              size: 72,
                              color: textGrey,
                            )
                          : Image.network(
                              url,
                              width: double.infinity,
                              height: 340,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.image_not_supported_outlined,
                                size: 64,
                                color: textGrey,
                              ),
                            ),
                    );
                  },
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: cardBorder),
                    ),
                    child: Text(
                      isAvailable ? 'Stok Tersedia' : 'Stok Habis',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isAvailable ? primaryBlue : favRed,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${safeIndex + 1}/$totalSlides',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (thumbWidgets.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Text(
                '${galleryUrls.length} Tampilan Tersedia',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: textGrey,
                ),
              ),
            ),
            SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                children: thumbWidgets,
              ),
            ),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryBlue, darkBlue],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_offer_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Promo Spesial BeliTine',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      'Berakhir dalam ',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: promoBlueBg,
                      ),
                    ),
                    _buildCountdownBox(
                      (_remainingSeconds ~/ 3600).toString().padLeft(2, '0'),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        ':',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _buildCountdownBox(
                      ((_remainingSeconds % 3600) ~/ 60).toString().padLeft(
                        2,
                        '0',
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        ':',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _buildCountdownBox(
                      (_remainingSeconds % 60).toString().padLeft(2, '0'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendationsGrid() {
    final gridCards = <Widget>[];
    for (var i = 0; i < recommendedProducts.length; i++) {
      final rawProd = recommendedProducts[i];
      if (rawProd is! Map) continue;
      final prodName = _firstNonEmpty(rawProd, [
        'name',
        'title',
      ], fallback: 'Produk');
      final prodPrice = _safeDouble(rawProd['price']);
      final rawImg = _firstNonEmpty(rawProd, [
        'image',
        'image_url',
        'thumbnail',
        'photo',
      ], fallback: '');
      final imgUrl = rawImg.isEmpty ? '' : ApiService.imageUrl(rawImg);
      final shop = _asMap(rawProd['shop']);
      final city = _firstNonEmpty(
        shop,
        ['city', 'province'],
        fallback: _firstNonEmpty(rawProd, [
          'city',
          'location',
        ], fallback: 'Indonesia'),
      );
      final sold = _safeInt(rawProd['sold'], fallback: 0);

      gridCards.add(
        GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductDetailScreen(product: rawProd),
              ),
            );
          },
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(13),
                    ),
                    child: imgUrl.isEmpty
                        ? Container(
                            color: softBlueBg,
                            child: const Center(
                              child: Icon(
                                Icons.shopping_bag_outlined,
                                color: primaryBlue,
                                size: 32,
                              ),
                            ),
                          )
                        : Image.network(
                            imgUrl,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: softBlueBg,
                              child: const Center(
                                child: Icon(
                                  Icons.image_not_supported_outlined,
                                  color: textGrey,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prodName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: textDark,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppHelper.formatRupiah(prodPrice),
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 12,
                            color: textGrey,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              city.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: textGrey,
                              ),
                            ),
                          ),
                          if (sold > 0)
                            Text(
                              '$sold terjual',
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: textGrey,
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

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
      color: bgWhite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(
                  color: primaryBlue,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Rekomendasi Untukmu',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isLoadingRecs)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: primaryBlue),
              ),
            )
          else if (gridCards.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cardBorder),
              ),
              child: Text(
                'Belum ada produk rekomendasi lain saat ini.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 12.5, color: textGrey),
              ),
            )
          else
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.70,
              children: gridCards,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _asMap(widget.product);
    final categoryMap = _asMap(p['category']);
    final shopMap = _asMap(p['shop']);

    final int maxStock = _safeInt(p['stock'], fallback: 1);
    final int soldCount = _safeInt(p['sold'], fallback: 0);
    final bool isAvailable = maxStock > 0;

    final String name = _safeStr(p['name'], fallback: 'Produk');
    final String categoryName = _safeStr(
      categoryMap['name'],
      fallback: 'Umum',
    ).trim();
    final String shopName = _safeStr(
      shopMap['shop_name'],
      fallback: 'Toko BeliTine',
    ).trim();
    final String shopCity = _safeStr(
      shopMap['city'],
      fallback: _safeStr(shopMap['address'], fallback: 'Indonesia'),
    ).trim();

    final String rawDesc = _safeStr(p['description']).trim();
    final String description = rawDesc.isNotEmpty
        ? rawDesc
        : 'Tidak ada deskripsi produk.';

    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: textDark),
        title: Text(
          'Detail Produk',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: textDark,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _handleFavoriteTap,
            icon: Icon(
              _isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _isFav ? favRed : textGrey,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildGallerySection(isAvailable),

            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        AppHelper.formatRupiah(p['price']),
                        style: GoogleFonts.poppins(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          color: primaryBlue,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            _formatSoldBadge(soldCount),
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: textGrey,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: _handleFavoriteTap,
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                _isFav
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: _isFav ? favRed : textGrey,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    style: GoogleFonts.poppins(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: textDark,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: softBlueBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          categoryName,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Stok: $maxStock',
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

            const SizedBox(height: 8),

            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: softBlueBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      color: primaryBlue,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                shopName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: textDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.verified_rounded,
                              size: 15,
                              color: primaryBlue,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          shopCity,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            color: textGrey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Deskripsi Produk',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      color: textGrey,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),

            _buildRecommendationsGrid(),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(top: BorderSide(color: cardBorder)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: bgWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: qty > 1 ? () => setState(() => qty--) : null,
                      icon: const Icon(Icons.remove_rounded, size: 18),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '$qty',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textDark,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: (isAvailable && qty < maxStock)
                          ? () => setState(() => qty++)
                          : null,
                      icon: const Icon(Icons.add_rounded, size: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: (isAdding || !isAvailable) ? null : _addToCart,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBlue,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: cardBorder,
                      disabledForegroundColor: textGrey,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 19),
                    label: Text(
                      !isAvailable
                          ? 'Stok Habis'
                          : (isAdding
                                ? 'Menambahkan...'
                                : 'Masukkan Keranjang'),
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
