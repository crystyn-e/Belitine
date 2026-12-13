import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import '../utils/app_motion.dart';
import 'product_detail_screen.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color bgWhite = Color(0xFFF3F4F6);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color favRed = Color(0xFFEF4444);

  bool _isLoading = true;
  Set<String> _favoriteIds = {};
  List _favoriteProducts = [];

  @override
  void initState() {
    super.initState();
    _loadWishlist();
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

  Future<void> _loadWishlist() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.getWishlists();
      final savedIds = <String>{};
      final matched = [];
      if (res is Map && res['status'] == true && res['data'] is List) {
        for (final item in res['data'] as List) {
          final row = _asStringMap(item);
          final product = _asStringMap(row['product']);
          final idStr = product['id']?.toString() ?? '';
          if (_hasText(idStr)) {
            savedIds.add(idStr);
            matched.add(product);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _favoriteIds = savedIds;
        _favoriteProducts = matched;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _removeFavorite(String productId) async {
    if (!_hasText(productId)) return;
    final id = int.tryParse(productId);
    if (id == null) return;
    final res = await ApiService.removeWishlist(id);
    if (res is! Map || res['status'] != true) {
      if (!mounted) return;
      AppHelper.showSnack(
        context,
        res is Map
            ? res['message']?.toString() ?? 'Gagal menghapus favorit'
            : 'Gagal menghapus favorit',
        isError: true,
      );
      return;
    }
    setState(() {
      _favoriteIds.remove(productId);
      _favoriteProducts.removeWhere(
        (p) => _asStringMap(p)['id']?.toString() == productId,
      );
    });
    if (!mounted) return;
    AppHelper.showSnack(context, 'Dihapus dari Favorit');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: textDark),
        title: Text(
          'Produk Favorit',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: textDark,
          ),
        ),
        centerTitle: true,
      ),
      body: AppAnimatedSwitcher(
        child: _isLoading
            ? const Center(
                key: ValueKey('wishlist-loading'),
                child: CircularProgressIndicator(color: primaryBlue),
              )
            : _favoriteProducts.isEmpty
            ? Center(
                key: const ValueKey('wishlist-empty'),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: primaryBlue.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.favorite_border_rounded,
                          size: 48,
                          color: primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Belum ada produk favorit',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tekan ikon hati pada katalog untuk menyimpan barang favoritmu.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: textGrey,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : RefreshIndicator(
                key: const ValueKey('wishlist-list'),
                color: primaryBlue,
                onRefresh: _loadWishlist,
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _favoriteProducts.length,
                  itemBuilder: (context, index) {
                    final prod = _asStringMap(_favoriteProducts[index]);
                    final idStr = prod['id']?.toString() ?? '';
                    final desc = prod['description']?.toString().trim() ?? '';

                    return AppAnimatedItem(
                      index: index,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(10),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProductDetailScreen(
                                  product: prod,
                                  isFavorite: true,
                                  onToggleFavorite: () =>
                                      _removeFavorite(idStr),
                                ),
                              ),
                            );
                            if (mounted) {
                              await _loadWishlist();
                            }
                          },
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              ApiService.imageUrl(prod['image']?.toString()),
                              width: 64,
                              height: 64,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 64,
                                height: 64,
                                color: bgWhite,
                                child: const Icon(
                                  Icons.image_rounded,
                                  color: textGrey,
                                ),
                              ),
                            ),
                          ),
                          title: Text(
                            prod['name']?.toString() ?? 'Produk',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: textDark,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_hasText(desc)) ...[
                                const SizedBox(height: 2),
                                Text(
                                  desc,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: textGrey,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                AppHelper.formatRupiah(prod['price']),
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: primaryBlue,
                                ),
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            onPressed: () => _removeFavorite(idStr),
                            icon: const Icon(
                              Icons.favorite_rounded,
                              color: favRed,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
