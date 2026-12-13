import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import '../utils/app_motion.dart';
import 'map_picker_screen.dart';
import 'product_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen>
    with SingleTickerProviderStateMixin {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color softBlueBg = Color(0xFFEFF6FF);
  static const Color bgWhite = Color(0xFFF3F4F6);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);

  static const _tabs = [
    {'key': 'all', 'label': 'Semua'},
    {'key': 'packed', 'label': 'Dikemas'},
    {'key': 'shipped', 'label': 'Dikirim'},
    {'key': 'completed', 'label': 'Selesai'},
    {'key': 'cancelled', 'label': 'Dibatalkan'},
  ];

  static const _statusColors = {
    'pending': Color(0xFFF59E0B),
    'paid': Color(0xFF0EA5E9),
    'packed': AppColors.primaryBlue,
    'shipped': AppColors.primaryBlue,
    'completed': AppColors.primaryBlue,
    'cancelled': Color(0xFFEF4444),
  };

  late final TabController _tabController;

  var orders = [];
  var recommendedProducts = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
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

  static Map<String, dynamic> _asStringMap(dynamic raw) {
    final res = <String, dynamic>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        res[_safeStr(k)] = v;
      });
    }
    return res;
  }

  static String _firstNonEmpty(
    dynamic rawMap,
    var keys, {
    String fallback = '',
  }) {
    final m = _asStringMap(rawMap);
    var result = fallback;
    var found = false;
    _forEachItem(keys, (k) {
      if (found) return;
      final candidate = _safeStr(m[_safeStr(k)]).trim();
      if (candidate.isNotEmpty) {
        result = candidate;
        found = true;
      }
    });
    return result;
  }

  static void _collectMaps(
    dynamic raw,
    void Function(Map<String, dynamic> m) add,
  ) {
    _forEachItem(raw, (item) {
      add(_asStringMap(item));
    });
    if (raw is Map) {
      for (final key in ['data', 'products', 'orders']) {
        final candidate = raw[key];
        var foundAny = false;
        _forEachItem(candidate, (item) {
          foundAny = true;
          add(_asStringMap(item));
        });
        if (foundAny) return;
      }
    }
  }

  // Pesanan dianggap belum diproses penjual jika status pending/paid
  // dan belum masuk tahap dikemas/dikirim/selesai/dibatalkan serta belum ada resi.
  static bool canEditOrder(Map<String, dynamic> ord) {
    final status = _safeStr(
      ord['order_status'],
      fallback: 'pending',
    ).toLowerCase();
    final sellerProcessed = _safeStr(ord['seller_processed']).toLowerCase();
    final tracking = _safeStr(ord['tracking_number']).trim();
    if (sellerProcessed == 'true' ||
        sellerProcessed == '1' ||
        sellerProcessed == 'yes') {
      return false;
    }
    if (tracking.isNotEmpty) return false;
    return status == 'pending' || status == 'paid';
  }

  static bool canCancelOrder(Map<String, dynamic> ord) {
    final status = _safeStr(
      ord['order_status'],
      fallback: 'pending',
    ).toLowerCase();
    return status == 'pending' || status == 'paid';
  }

  static String _statusTitle(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Menunggu Pembayaran / Diproses';
      case 'paid':
        return 'Sudah Dibayar • Menunggu Penjual';
      case 'packed':
        return 'Sedang Dikemas Penjual';
      case 'shipped':
        return 'Pesanan Sedang Dikirim';
      case 'completed':
        return 'Pesanan Selesai';
      case 'cancelled':
        return 'Pesanan Dibatalkan';
      default:
        return status.toUpperCase();
    }
  }

  static String _statusSubtitle(String status, Map<String, dynamic> ord) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Selesaikan pembayaran atau edit detail pesanan sebelum diproses penjual.';
      case 'paid':
        return 'Pembayaran tercatat. Kamu masih bisa mengedit atau membatalkan sebelum diproses penjual.';
      case 'packed':
        return 'Penjual sedang menyiapkan & mengemas paket pesananmu.';
      case 'shipped':
        final resi = _safeStr(ord['tracking_number']).trim();
        return resi.isNotEmpty
            ? 'Paket sedang dalam perjalanan menuju alamatmu (Resi: $resi).'
            : 'Paket sedang dalam perjalanan menuju alamatmu.';
      case 'completed':
        return 'Transaksi selesai. Terima kasih telah berbelanja di BeliTine.';
      case 'cancelled':
        final reason = _firstNonEmpty(ord, const [
          'cancel_reason',
          'cancellation_reason',
          'note',
        ], fallback: '');
        return reason.isNotEmpty
            ? 'Alasan pembatalan: $reason'
            : 'Pesanan ini telah dibatalkan.';
      default:
        return 'Status pesanan terkini.';
    }
  }

  Future<void> _loadData() async {
    setState(() => isLoading = true);
    try {
      final results = await Future.wait<dynamic>([
        ApiService.getMyOrders(),
        ApiService.getProducts(),
      ]);

      final parsedOrders = [];
      _collectMaps(results[0], (m) => parsedOrders.add(m));

      final parsedProducts = [];
      _collectMaps(results[1], (m) => parsedProducts.add(m));

      if (mounted) {
        setState(() {
          orders = parsedOrders;
          recommendedProducts = parsedProducts;
        });
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _forOrdersInTab(
    String tabKey,
    void Function(Map<String, dynamic> ord) add,
  ) {
    _forEachItem(orders, (rawOrd) {
      final ord = _asStringMap(rawOrd);
      if (tabKey == 'all') {
        add(ord);
      } else {
        final status = _safeStr(
          ord['order_status'],
          fallback: 'pending',
        ).toLowerCase();
        if (status == tabKey) {
          add(ord);
        }
      }
    });
  }

  Future<void> _openMidtransPayment(String snapUrl) async {
    final uri = Uri.parse(snapUrl);
    final launched = await launchUrl(
      uri,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      webOnlyWindowName: kIsWeb ? '_blank' : null,
    );
    if (!launched && mounted) {
      AppHelper.showSnack(
        context,
        'Gagal membuka halaman pembayaran Midtrans',
        isError: true,
      );
    }
    if (mounted) {
      await _loadData();
    }
  }

  // Halaman baru untuk edit pesanan (bukan popup/bottom sheet)
  Future<bool> _openEditOrderPage(Map<String, dynamic> ord) async {
    final orderId = _safeInt(ord['id'], fallback: 0);
    if (orderId <= 0) return false;

    final saved = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _EditOrderPage(order: ord)),
    );

    if (saved == true && mounted) {
      AppHelper.showSnack(context, 'Perubahan pesanan berhasil disimpan.');
      await _loadData();
      return true;
    }
    return false;
  }

  Future<bool> _confirmCancel(int orderId, String invoiceCode) async {
    final reasonCtrl = TextEditingController();
    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Batalkan Pesanan',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textDark,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Yakin ingin membatalkan pesanan $invoiceCode? Stok produk akan dikembalikan otomatis.',
              style: GoogleFonts.poppins(fontSize: 12.5, color: textGrey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              style: GoogleFonts.poppins(fontSize: 12.5, color: textDark),
              decoration: InputDecoration(
                hintText: 'Alasan pembatalan (opsional)',
                hintStyle: GoogleFonts.poppins(fontSize: 12, color: textGrey),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Kembali',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: textGrey,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Ya, Batalkan',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    final reasonText = reasonCtrl.text.trim();
    reasonCtrl.dispose();

    if (shouldCancel != true || !mounted) return false;

    final res = await ApiService.cancelOrder(
      orderId,
      reason: reasonText.isEmpty ? null : reasonText,
    );
    if (!mounted) return false;
    if (res is Map && res['status'] == true) {
      AppHelper.showSnack(
        context,
        _safeStr(
          res['message'],
          fallback: 'Pesanan berhasil dibatalkan dan stok dikembalikan.',
        ),
      );
      await _loadData();
      return true;
    } else {
      AppHelper.showSnack(
        context,
        res is Map && res['message'] != null
            ? _safeStr(res['message'], fallback: 'Gagal membatalkan pesanan')
            : 'Gagal membatalkan pesanan',
        isError: true,
      );
      return false;
    }
  }

  Future<bool> _confirmComplete(int orderId) async {
    final res = await ApiService.completeOrder(orderId);
    if (!mounted) return false;
    if (res is Map && res['status'] == true) {
      AppHelper.showSnack(
        context,
        'Pesanan selesai! Terima kasih telah berbelanja.',
      );
      await _loadData();
      return true;
    } else {
      AppHelper.showSnack(
        context,
        res is Map && res['message'] != null
            ? _safeStr(res['message'], fallback: 'Gagal menyelesaikan pesanan')
            : 'Gagal menyelesaikan pesanan',
        isError: true,
      );
      return false;
    }
  }

  Future<void> _openOrderDetail(Map<String, dynamic> initialOrder) async {
    final initialId = _safeInt(initialOrder['id'], fallback: 0);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ShopeeOrderDetailScreen(
          initialOrder: initialOrder,
          orderId: initialId,
          onRefreshOrders: () async {
            await _loadData();
            if (initialId <= 0) return null;
            for (final raw in orders) {
              final m = _asStringMap(raw);
              if (_safeInt(m['id'], fallback: 0) == initialId) {
                return m;
              }
            }
            return null;
          },
          onPayMidtrans: _openMidtransPayment,
          onEditOrder: _openEditOrderPage,
          onCancelOrder: _confirmCancel,
          onCompleteOrder: _confirmComplete,
        ),
      ),
    );
    if (mounted) {
      await _loadData();
    }
  }

  Future<void> _openProductDetail(Map<String, dynamic> product) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(product: product),
      ),
    );
  }

  Widget _productThumb(String imgUrl, {double size = 62}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: imgUrl.isEmpty
          ? Container(
              width: size,
              height: size,
              color: softBlueBg,
              child: const Icon(
                Icons.shopping_bag_outlined,
                color: primaryBlue,
                size: 26,
              ),
            )
          : Image.network(
              imgUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: size,
                height: size,
                color: softBlueBg,
                child: const Icon(
                  Icons.image_not_supported_outlined,
                  color: textGrey,
                  size: 24,
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabWidgets = <Tab>[];
    final tabViews = <Widget>[];
    for (final t in _tabs) {
      final tMap = _asStringMap(t);
      tabWidgets.add(Tab(text: _safeStr(tMap['label'])));
      tabViews.add(_buildTabContent(_safeStr(tMap['key'], fallback: 'all')));
    }

    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Pesanan Saya',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textDark,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(46),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: primaryBlue,
              unselectedLabelColor: textGrey,
              indicatorColor: primaryBlue,
              indicatorWeight: 2.5,
              labelStyle: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              tabs: tabWidgets,
            ),
          ),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : TabBarView(controller: _tabController, children: tabViews),
    );
  }

  Widget _buildTabContent(String tabKey) {
    final filtered = [];
    _forOrdersInTab(tabKey, (ord) => filtered.add(ord));
    return RefreshIndicator(
      onRefresh: _loadData,
      color: primaryBlue,
      child: filtered.isEmpty
          ? _emptyWithRecommendations()
          : _buildOrderList(filtered),
    );
  }

  Widget _buildOrderList(var orderItems) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      itemCount: orderItems.length,
      itemBuilder: (context, index) {
        final ord = _asStringMap(orderItems[index]);
        final status = _safeStr(
          ord['order_status'],
          fallback: 'pending',
        ).toLowerCase();
        final statusColor = _statusColors[status] ?? textGrey;
        final shopMap = _asStringMap(ord['shop']);
        final shopName = _firstNonEmpty(shopMap, const [
          'shop_name',
          'name',
        ], fallback: 'Toko BeliTine');
        final orderId = _safeInt(ord['id'], fallback: 0);
        final invoiceCode = _safeStr(ord['invoice_code'], fallback: '-');
        final trackingNumber = _safeStr(ord['tracking_number']).trim();
        final editable = orderId > 0 && canEditOrder(ord);
        final cancellable = orderId > 0 && canCancelOrder(ord);

        var itemsSubtotal = 0.0;
        final lineWidgets = <Widget>[];
        _forEachItem(ord['items'], (it) {
          final itemMap = _asStringMap(it);
          final prodMap = _asStringMap(itemMap['product']);
          final qty = _safeInt(itemMap['qty'], fallback: 1);
          final price = _safeDouble(itemMap['price'] ?? prodMap['price']);
          final lineTotal = price * qty;
          itemsSubtotal += lineTotal;

          final prodName = _firstNonEmpty(
            prodMap,
            const ['name', 'title'],
            fallback: _firstNonEmpty(itemMap, const [
              'product_name',
              'name',
            ], fallback: 'Produk'),
          );
          final prodDesc = _firstNonEmpty(
            prodMap,
            const ['description', 'desc', 'detail'],
            fallback: _firstNonEmpty(itemMap, const [
              'description',
              'desc',
              'note',
            ], fallback: ''),
          );
          final rawImg = _firstNonEmpty(
            prodMap,
            const ['image', 'image_url', 'thumbnail', 'photo'],
            fallback: _firstNonEmpty(itemMap, const [
              'product_image',
              'image',
              'image_url',
              'thumbnail',
            ], fallback: ''),
          );
          final imgUrl = rawImg.isEmpty ? '' : ApiService.imageUrl(rawImg);

          lineWidgets.add(
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _productThumb(imgUrl, size: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prodName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: textDark,
                          ),
                        ),
                        if (prodDesc.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            prodDesc,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              height: 1.35,
                              color: textGrey,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '×$qty • ${AppHelper.formatRupiah(price)}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textGrey,
                              ),
                            ),
                            Text(
                              AppHelper.formatRupiah(lineTotal),
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textDark,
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
          );
        });

        final shippingCost = _safeDouble(ord['shipping_cost']);
        final rawTotal = _safeDouble(ord['total_price']);
        final displayTotal = rawTotal > 0.0
            ? rawTotal
            : (itemsSubtotal + shippingCost);
        final displaySubtotal = itemsSubtotal > 0.0
            ? itemsSubtotal
            : (displayTotal > shippingCost
                  ? displayTotal - shippingCost
                  : displayTotal);

        return AppAnimatedItem(
          index: index,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _openOrderDetail(ord),
              child: Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.storefront_rounded,
                                size: 16,
                                color: primaryBlue,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                shopName,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: textDark,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: textGrey,
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20, color: Color(0xFFF1F5F9)),
                      ...lineWidgets,
                      if (trackingNumber.isNotEmpty) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: softBlueBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'No. Resi: $trackingNumber',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: primaryBlue,
                            ),
                          ),
                        ),
                      ],
                      const Divider(height: 18, color: Color(0xFFF1F5F9)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Subtotal Produk',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: textGrey,
                            ),
                          ),
                          Text(
                            AppHelper.formatRupiah(displaySubtotal),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textDark,
                            ),
                          ),
                        ],
                      ),
                      if (shippingCost > 0.0) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Ongkos Kirim',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: textGrey,
                              ),
                            ),
                            Text(
                              AppHelper.formatRupiah(shippingCost),
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Invoice: $invoiceCode',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: textGrey,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Total: ${AppHelper.formatRupiah(displayTotal)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (_safeStr(ord['payment_method']) ==
                                      'MIDTRANS' &&
                                  _safeStr(ord['payment_status']) == 'unpaid' &&
                                  ord['snap_token'] != null)
                                ElevatedButton(
                                  onPressed: () async {
                                    final snapUrl =
                                        'https://app.sandbox.midtrans.com/snap/v2/vtweb/${ord['snap_token']}';
                                    await _openMidtransPayment(snapUrl);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryBlue,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    'Bayar',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              if (editable)
                                OutlinedButton(
                                  onPressed: () => _openEditOrderPage(ord),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: primaryBlue,
                                    side: const BorderSide(color: primaryBlue),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    'Edit',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              if (cancellable)
                                OutlinedButton(
                                  onPressed: () =>
                                      _confirmCancel(orderId, invoiceCode),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFEF4444),
                                    side: const BorderSide(
                                      color: Color(0xFFEF4444),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    'Batalkan',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              if (status == 'shipped' && orderId > 0)
                                ElevatedButton(
                                  onPressed: () => _confirmComplete(orderId),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryBlue,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    'Selesai',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _emptyWithRecommendations() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 100),
      children: [
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _coloredClipboardIllustration(),
              const SizedBox(height: 14),
              Text(
                'Belum ada pesanan',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 15.5,
                  color: textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Geser tab di atas atau cek rekomendasi di bawah',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 12.5, color: textGrey),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            const Expanded(child: Divider(color: cardBorder, thickness: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Kamu Mungkin Juga Suka',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textGrey,
                ),
              ),
            ),
            const Expanded(child: Divider(color: cardBorder, thickness: 1)),
          ],
        ),
        const SizedBox(height: 16),
        if (recommendedProducts.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
            ),
            child: Text(
              'Belum ada rekomendasi produk saat ini.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12.5, color: textGrey),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: recommendedProducts.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.68,
            ),
            itemBuilder: (context, idx) {
              final prod = _asStringMap(recommendedProducts[idx]);
              final name = _firstNonEmpty(prod, const [
                'name',
                'title',
              ], fallback: 'Produk');
              final desc = _firstNonEmpty(prod, const [
                'description',
                'desc',
                'detail',
              ], fallback: '');
              final price = _safeDouble(prod['price']);
              final rawImg = _firstNonEmpty(prod, const [
                'image',
                'image_url',
                'thumbnail',
                'photo',
              ], fallback: '');
              final imgUrl = rawImg.isEmpty ? '' : ApiService.imageUrl(rawImg);
              final shopMap = _asStringMap(prod['shop']);
              final location = _firstNonEmpty(
                shopMap,
                const ['city', 'province'],
                fallback: _firstNonEmpty(prod, const [
                  'city',
                  'location',
                ], fallback: 'Indonesia'),
              );

              return AppAnimatedItem(
                index: idx,
                child: GestureDetector(
                  onTap: () => _openProductDetail(prod),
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
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: textDark,
                                ),
                              ),
                              if (desc.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  desc,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: textGrey,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 5),
                              Text(
                                AppHelper.formatRupiah(price),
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
                                      location.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: textGrey,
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
            },
          ),
      ],
    );
  }

  Widget _coloredClipboardIllustration() {
    return SizedBox(
      width: 112,
      height: 112,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: Color(0xFFE2E8F0),
              shape: BoxShape.circle,
            ),
          ),
          Positioned(
            top: 22,
            child: Container(
              width: 58,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: primaryBlue, width: 2.2),
              ),
              padding: const EdgeInsets.fromLTRB(10, 16, 10, 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: primaryBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFBFDBFE),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: primaryBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFBFDBFE),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: primaryBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFBFDBFE),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 15,
            child: Container(
              width: 28,
              height: 11,
              decoration: BoxDecoration(
                color: primaryBlue,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: Transform.rotate(
              angle: 0.65,
              child: Container(
                width: 11,
                height: 36,
                decoration: BoxDecoration(
                  color: primaryBlue,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditOrderPage extends StatefulWidget {
  final Map<String, dynamic> order;

  const _EditOrderPage({required this.order});

  @override
  State<_EditOrderPage> createState() => _EditOrderPageState();
}

class _EditOrderPageState extends State<_EditOrderPage> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color softBlueBg = Color(0xFFEFF6FF);
  static const Color bgWhite = Color(0xFFF3F4F6);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _recipientCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _noteCtrl;

  var _shippingTier = 'REGULAR';
  var _rawItems = [];
  var _editableQtys = <int>[];
  var _isSaving = false;
  var _isLoadingProfile = false;
  var _isCalculatingShipping = true;
  var _isApplyingAddress = false;
  double _regularShippingCost = 0;
  double _cargoShippingCost = 0;
  double _distanceKm = 0;
  String? _shippingError;
  int _shippingRequestId = 0;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    final ord = _OrdersScreenState._asStringMap(widget.order);

    _recipientCtrl = TextEditingController(
      text: _OrdersScreenState._firstNonEmpty(ord, const [
        'recipient_name',
        'buyer_name',
        'customer_name',
      ], fallback: ''),
    );
    _phoneCtrl = TextEditingController(
      text: _OrdersScreenState._firstNonEmpty(ord, const [
        'recipient_phone',
        'buyer_phone',
        'phone',
      ], fallback: ''),
    );
    _addressCtrl = TextEditingController(
      text: _OrdersScreenState._firstNonEmpty(ord, const [
        'shipping_address',
        'address',
        'buyer_address',
      ], fallback: ''),
    );
    _latitude = double.tryParse(ord['buyer_latitude']?.toString() ?? '');
    _longitude = double.tryParse(ord['buyer_longitude']?.toString() ?? '');
    _addressCtrl.addListener(_handleManualAddressChange);
    _noteCtrl = TextEditingController(
      text: _OrdersScreenState._firstNonEmpty(ord, const [
        'note',
        'buyer_note',
        'shipping_note',
      ], fallback: ''),
    );

    final savedTier = _OrdersScreenState._firstNonEmpty(ord, const [
      'shipping_tier',
    ]).toUpperCase();
    final methodRaw = _OrdersScreenState._firstNonEmpty(ord, const [
      'shipping_method',
      'courier',
    ]).toUpperCase();
    _shippingTier =
        savedTier == 'CARGO' ||
            (savedTier.isEmpty &&
                (methodRaw == 'CARGO' || methodRaw.contains('KARGO')))
        ? 'CARGO'
        : 'REGULAR';

    final itemsList = [];
    final qtysList = <int>[];
    _OrdersScreenState._forEachItem(ord['items'], (it) {
      final itemMap = _OrdersScreenState._asStringMap(it);
      final prodMap = _OrdersScreenState._asStringMap(itemMap['product']);
      final itemId = _OrdersScreenState._safeInt(itemMap['id'], fallback: 0);
      final productId = _OrdersScreenState._safeInt(
        itemMap['product_id'] ?? prodMap['id'],
        fallback: 0,
      );
      final qty = _OrdersScreenState._safeInt(
        itemMap['qty'],
        fallback: 1,
      ).clamp(1, 999);
      final maxStockRaw = _OrdersScreenState._safeInt(
        prodMap['stock'],
        fallback: 99,
      );
      final maxStock = maxStockRaw < qty ? qty : maxStockRaw;
      final price = _OrdersScreenState._safeDouble(
        itemMap['price'] ?? prodMap['price'],
      );
      final name = _OrdersScreenState._firstNonEmpty(
        prodMap,
        const ['name', 'title'],
        fallback: _OrdersScreenState._firstNonEmpty(itemMap, const [
          'product_name',
          'name',
        ], fallback: 'Produk'),
      );
      final rawImg = _OrdersScreenState._firstNonEmpty(
        prodMap,
        const ['image', 'image_url', 'thumbnail', 'photo'],
        fallback: _OrdersScreenState._firstNonEmpty(itemMap, const [
          'product_image',
          'image',
          'image_url',
          'thumbnail',
        ], fallback: ''),
      );

      itemsList.add({
        'id': itemId,
        'product_id': productId,
        'name': name,
        'price': price,
        'qty': qty,
        'max_stock': maxStock,
        'image_url': rawImg.isEmpty ? '' : ApiService.imageUrl(rawImg),
      });
      qtysList.add(qty);
    });

    _rawItems = itemsList;
    _editableQtys = qtysList;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recalculateShipping();
    });
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.removeListener(_handleManualAddressChange);
    _addressCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _handleManualAddressChange() {
    if (_isApplyingAddress || (_latitude == null && _longitude == null)) return;
    _shippingRequestId++;
    setState(() {
      _latitude = null;
      _longitude = null;
      _regularShippingCost = 0;
      _cargoShippingCost = 0;
      _distanceKm = 0;
      _isCalculatingShipping = false;
      _shippingError = 'Pilih titik alamat di peta untuk menghitung ongkir.';
    });
  }

  int _orderShopId(Map<String, dynamic> order) {
    final shopId = _OrdersScreenState._safeInt(
      order['shop_id'] ?? _OrdersScreenState._asStringMap(order['shop'])['id'],
      fallback: 0,
    );
    if (shopId > 0) return shopId;
    var found = 0;
    _OrdersScreenState._forEachItem(order['items'], (item) {
      if (found > 0) return;
      final itemMap = _OrdersScreenState._asStringMap(item);
      final product = _OrdersScreenState._asStringMap(itemMap['product']);
      final shop = _OrdersScreenState._asStringMap(product['shop']);
      found = _OrdersScreenState._safeInt(
        product['shop_id'] ?? shop['id'],
        fallback: 0,
      );
    });
    return found;
  }

  double get _selectedShippingCost =>
      _shippingTier == 'CARGO' ? _cargoShippingCost : _regularShippingCost;

  Future<void> _recalculateShipping() async {
    final requestId = ++_shippingRequestId;
    final latitude = _latitude;
    final longitude = _longitude;
    final order = _OrdersScreenState._asStringMap(widget.order);
    final shopId = _orderShopId(order);
    if (latitude == null || longitude == null) {
      setState(() {
        _regularShippingCost = 0;
        _cargoShippingCost = 0;
        _distanceKm = 0;
        _isCalculatingShipping = false;
        _shippingError = 'Pilih titik alamat di peta untuk menghitung ongkir.';
      });
      return;
    }
    if (shopId <= 0) {
      setState(() {
        _regularShippingCost = 0;
        _cargoShippingCost = 0;
        _distanceKm = 0;
        _isCalculatingShipping = false;
        _shippingError =
            'Data toko pesanan tidak tersedia untuk menghitung ongkir.';
      });
      return;
    }

    setState(() {
      _regularShippingCost = 0;
      _cargoShippingCost = 0;
      _distanceKm = 0;
      _isCalculatingShipping = true;
      _shippingError = null;
    });

    try {
      final estimates = await Future.wait([
        ApiService.estimateShipping(
          shopId: shopId,
          buyerLat: latitude,
          buyerLng: longitude,
          tier: 'REGULAR',
        ),
        ApiService.estimateShipping(
          shopId: shopId,
          buyerLat: latitude,
          buyerLng: longitude,
          tier: 'CARGO',
        ),
      ]);
      if (!mounted || requestId != _shippingRequestId) return;

      final regular = _OrdersScreenState._asStringMap(estimates[0]);
      final cargo = _OrdersScreenState._asStringMap(estimates[1]);
      if (regular['status'] != true || cargo['status'] != true) {
        final failed = regular['status'] != true ? regular : cargo;
        throw Exception(
          failed['message']?.toString() ?? 'Gagal menghitung ongkir.',
        );
      }

      final regularData = _OrdersScreenState._asStringMap(regular['data']);
      final cargoData = _OrdersScreenState._asStringMap(cargo['data']);
      final regularCost = double.tryParse(
        regularData['shipping_cost']?.toString() ?? '',
      );
      final cargoCost = double.tryParse(
        cargoData['shipping_cost']?.toString() ?? '',
      );
      final distance = double.tryParse(
        regularData['distance_km']?.toString() ?? '',
      );
      if (regularCost == null || cargoCost == null || distance == null) {
        throw const FormatException('Respons ongkir dari server tidak valid.');
      }

      setState(() {
        _regularShippingCost = regularCost;
        _cargoShippingCost = cargoCost;
        _distanceKm = distance;
        _isCalculatingShipping = false;
        _shippingError = null;
      });
    } catch (error) {
      if (!mounted || requestId != _shippingRequestId) return;
      setState(() {
        _regularShippingCost = 0;
        _cargoShippingCost = 0;
        _distanceKm = 0;
        _isCalculatingShipping = false;
        _shippingError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _fillFromProfile() async {
    setState(() => _isLoadingProfile = true);
    try {
      final res = await ApiService.getProfile();
      if (!mounted) return;
      final mapRes = _OrdersScreenState._asStringMap(res);
      final profile = _OrdersScreenState._asStringMap(
        mapRes['user'] ?? mapRes['data'] ?? mapRes,
      );
      final name = _OrdersScreenState._firstNonEmpty(profile, const [
        'name',
      ], fallback: _recipientCtrl.text);
      final phone = _OrdersScreenState._firstNonEmpty(profile, const [
        'phone',
      ], fallback: _phoneCtrl.text);
      final addr = _OrdersScreenState._firstNonEmpty(profile, const [
        'address',
      ], fallback: _addressCtrl.text);
      final latitude = double.tryParse(profile['latitude']?.toString() ?? '');
      final longitude = double.tryParse(profile['longitude']?.toString() ?? '');

      if (addr.trim().isEmpty) {
        AppHelper.showSnack(
          context,
          'Alamat di profil belum terisi.',
          isError: true,
        );
        return;
      }

      _isApplyingAddress = true;
      setState(() {
        if (name.trim().isNotEmpty) _recipientCtrl.text = name.trim();
        if (phone.trim().isNotEmpty) _phoneCtrl.text = phone.trim();
        _addressCtrl.text = addr.trim();
        _latitude = latitude;
        _longitude = longitude;
      });
      _isApplyingAddress = false;
      await _recalculateShipping();
      if (!mounted) return;
      AppHelper.showSnack(context, 'Data alamat profil berhasil diisikan.');
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  Future<void> _saveChanges() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_latitude == null || _longitude == null) {
      AppHelper.showSnack(
        context,
        'Pilih titik alamat pengiriman pada peta.',
        isError: true,
      );
      return;
    }
    if (_isCalculatingShipping || _shippingError != null) {
      AppHelper.showSnack(
        context,
        _shippingError ?? 'Tunggu sampai ongkir selesai dihitung.',
        isError: true,
      );
      return;
    }

    final ord = _OrdersScreenState._asStringMap(widget.order);
    final orderId = _OrdersScreenState._safeInt(ord['id'], fallback: 0);
    if (orderId <= 0) {
      AppHelper.showSnack(context, 'ID pesanan tidak valid.', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updatedItemsPayload = <Map<String, dynamic>>[];
      for (var i = 0; i < _rawItems.length; i++) {
        final item = _OrdersScreenState._asStringMap(_rawItems[i]);
        final iid = _OrdersScreenState._safeInt(item['id'], fallback: 0);
        final pid = _OrdersScreenState._safeInt(
          item['product_id'],
          fallback: 0,
        );
        updatedItemsPayload.add({
          if (iid > 0) 'id': iid,
          if (pid > 0) 'product_id': pid,
          'qty': _editableQtys[i],
        });
      }

      final noteParts = <String>[];
      if (_recipientCtrl.text.trim().isNotEmpty) {
        noteParts.add('Penerima: ${_recipientCtrl.text.trim()}');
      }
      if (_phoneCtrl.text.trim().isNotEmpty) {
        noteParts.add('HP: ${_phoneCtrl.text.trim()}');
      }
      if (_noteCtrl.text.trim().isNotEmpty) {
        noteParts.add(_noteCtrl.text.trim());
      }

      final apiRes = await ApiService.editOrder(
        orderId,
        shippingAddress: _addressCtrl.text.trim(),
        shippingTier: _shippingTier,
        items: updatedItemsPayload.isEmpty ? null : updatedItemsPayload,
        note: noteParts.join(' | '),
        buyerLatitude: _latitude,
        buyerLongitude: _longitude,
      );

      if (!mounted) return;
      if (apiRes is Map && apiRes['status'] == true) {
        Navigator.pop(context, true);
      } else {
        AppHelper.showSnack(
          context,
          apiRes is Map && apiRes['message'] != null
              ? _OrdersScreenState._safeStr(
                  apiRes['message'],
                  fallback: 'Gagal menyimpan perubahan pesanan',
                )
              : 'Gagal menyimpan perubahan pesanan',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ord = _OrdersScreenState._asStringMap(widget.order);
    final invoiceCode = _OrdersScreenState._safeStr(
      ord['invoice_code'],
      fallback: '-',
    );

    var newSubtotal = 0.0;
    for (var i = 0; i < _rawItems.length; i++) {
      final item = _OrdersScreenState._asStringMap(_rawItems[i]);
      newSubtotal +=
          _OrdersScreenState._safeDouble(item['price']) * _editableQtys[i];
    }
    if (newSubtotal <= 0) {
      newSubtotal = _OrdersScreenState._safeDouble(ord['subtotal']);
    }
    final estimatedTotal = newSubtotal + _selectedShippingCost;

    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: Text(
          'Edit Pesanan',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textDark,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: softBlueBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: primaryBlue,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Invoice $invoiceCode belum diproses penjual. Lengkapi data pengiriman sama seperti saat membuat pesanan.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: primaryBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Form Alamat Pengiriman (sama seperti buat pesanan baru)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFF1F5F9)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: primaryBlue,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Alamat Pengiriman',
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: textDark,
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: _isLoadingProfile ? null : _fillFromProfile,
                        icon: _isLoadingProfile
                            ? const SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.person_pin_circle_outlined,
                                size: 16,
                              ),
                        label: Text(
                          'Alamat Profil',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  TextFormField(
                    controller: _recipientCtrl,
                    style: GoogleFonts.poppins(fontSize: 12.5, color: textDark),
                    decoration: InputDecoration(
                      labelText: 'Nama Penerima',
                      hintText: 'Masukkan nama lengkap penerima',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: GoogleFonts.poppins(fontSize: 12.5, color: textDark),
                    decoration: InputDecoration(
                      labelText: 'Nomor Telepon / WhatsApp',
                      hintText: 'Contoh: 081234567890',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 3,
                    style: GoogleFonts.poppins(fontSize: 12.5, color: textDark),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Alamat pengiriman wajib diisi';
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: 'Alamat Lengkap',
                      hintText:
                          'Nama jalan, nomor rumah, RT/RW, kelurahan, kecamatan, kota',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final location = await Navigator.push<MapLocation>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MapPickerScreen(
                            initialLatitude: _latitude,
                            initialLongitude: _longitude,
                            initialAddress: _addressCtrl.text,
                          ),
                        ),
                      );
                      if (location == null || !mounted) return;
                      _isApplyingAddress = true;
                      setState(() {
                        _latitude = location.latitude;
                        _longitude = location.longitude;
                        _addressCtrl.text = location.address;
                      });
                      _isApplyingAddress = false;
                      await _recalculateShipping();
                    },
                    icon: const Icon(Icons.map_outlined),
                    label: Text(
                      _latitude == null
                          ? 'Tentukan titik alamat di peta'
                          : 'Titik alamat dipilih di peta',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Opsi Pengiriman',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _isCalculatingShipping
                            ? 'Menghitung...'
                            : 'Jarak: ${_distanceKm.toStringAsFixed(1)} km',
                        style: GoogleFonts.poppins(
                          color: textGrey,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                  if (_shippingError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _shippingError!,
                      style: GoogleFonts.poppins(
                        color: const Color(0xFFDC2626),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                  RadioGroup<String>(
                    groupValue: _shippingTier,
                    onChanged: (tier) {
                      if (tier == null ||
                          _latitude == null ||
                          _isCalculatingShipping) {
                        return;
                      }
                      setState(() => _shippingTier = tier);
                      _recalculateShipping();
                    },
                    child: Column(
                      children: [
                        RadioListTile<String>(
                          contentPadding: EdgeInsets.zero,
                          enabled: _latitude != null && !_isCalculatingShipping,
                          title: const Text('Reguler'),
                          subtitle: Text(
                            _isCalculatingShipping
                                ? 'Menghitung ongkir...'
                                : AppHelper.formatRupiah(_regularShippingCost),
                          ),
                          value: 'REGULAR',
                        ),
                        RadioListTile<String>(
                          contentPadding: EdgeInsets.zero,
                          enabled: _latitude != null && !_isCalculatingShipping,
                          title: const Text('Kargo'),
                          subtitle: Text(
                            _isCalculatingShipping
                                ? 'Menghitung ongkir...'
                                : AppHelper.formatRupiah(_cargoShippingCost),
                          ),
                          value: 'CARGO',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _noteCtrl,
                    maxLines: 2,
                    style: GoogleFonts.poppins(fontSize: 12.5, color: textDark),
                    decoration: InputDecoration(
                      labelText: 'Catatan untuk Penjual (Opsional)',
                      hintText: 'Contoh: Titip di satpam / packing aman...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_rawItems.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.shopping_bag_outlined,
                          size: 18,
                          color: primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Jumlah Produk',
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: textDark,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16, color: Color(0xFFF1F5F9)),
                    ...List.generate(_rawItems.length, (idx) {
                      final item = _OrdersScreenState._asStringMap(
                        _rawItems[idx],
                      );
                      final qtyNow = _editableQtys[idx];
                      final maxStock = _OrdersScreenState._safeInt(
                        item['max_stock'],
                        fallback: 99,
                      );
                      final imgUrl = _OrdersScreenState._safeStr(
                        item['image_url'],
                      );

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: bgWhite,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: cardBorder),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: imgUrl.isEmpty
                                  ? Container(
                                      width: 48,
                                      height: 48,
                                      color: softBlueBg,
                                      child: const Icon(
                                        Icons.shopping_bag_outlined,
                                        color: primaryBlue,
                                      ),
                                    )
                                  : Image.network(
                                      imgUrl,
                                      width: 48,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 48,
                                        height: 48,
                                        color: softBlueBg,
                                        child: const Icon(
                                          Icons.image_not_supported_outlined,
                                          color: textGrey,
                                        ),
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _OrdersScreenState._safeStr(item['name']),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: textDark,
                                    ),
                                  ),
                                  Text(
                                    AppHelper.formatRupiah(
                                      _OrdersScreenState._safeDouble(
                                        item['price'],
                                      ),
                                    ),
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      color: textGrey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: qtyNow > 1
                                      ? () => setState(
                                          () => _editableQtys[idx] = qtyNow - 1,
                                        )
                                      : null,
                                  icon: const Icon(
                                    Icons.remove_circle_outline,
                                    size: 20,
                                  ),
                                ),
                                Text(
                                  '$qtyNow',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: textDark,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: qtyNow < maxStock
                                      ? () => setState(
                                          () => _editableQtys[idx] = qtyNow + 1,
                                        )
                                      : null,
                                  icon: const Icon(
                                    Icons.add_circle_outline,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: cardBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Perkiraan Total',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: textGrey,
                      ),
                    ),
                    Text(
                      AppHelper.formatRupiah(estimatedTotal),
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: _isSaving ? null : _saveChanges,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Simpan Perubahan',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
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

class _ShopeeOrderDetailScreen extends StatefulWidget {
  final Map<String, dynamic> initialOrder;
  final int orderId;
  final Future<Map<String, dynamic>?> Function() onRefreshOrders;
  final Future<void> Function(String snapUrl) onPayMidtrans;
  final Future<bool> Function(Map<String, dynamic> order) onEditOrder;
  final Future<bool> Function(int orderId, String invoiceCode) onCancelOrder;
  final Future<bool> Function(int orderId) onCompleteOrder;

  const _ShopeeOrderDetailScreen({
    super.key,
    required this.initialOrder,
    required this.orderId,
    required this.onRefreshOrders,
    required this.onPayMidtrans,
    required this.onEditOrder,
    required this.onCancelOrder,
    required this.onCompleteOrder,
  });

  @override
  State<_ShopeeOrderDetailScreen> createState() =>
      _ShopeeOrderDetailScreenState();
}

class _ShopeeOrderDetailScreenState extends State<_ShopeeOrderDetailScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color softBlueBg = Color(0xFFEFF6FF);
  static const Color bgWhite = Color(0xFFF3F4F6);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);

  late Map<String, dynamic> ord;
  bool isBusy = false;

  @override
  void initState() {
    super.initState();
    ord = Map<String, dynamic>.from(widget.initialOrder);
  }

  Future<void> _reloadCurrentOrder() async {
    final latest = await widget.onRefreshOrders();
    if (latest != null && mounted) {
      setState(() => ord = latest);
    }
  }

  void _copyValue(String label, String value) {
    if (value.trim().isEmpty || value == '-') return;
    Clipboard.setData(ClipboardData(text: value.trim()));
    AppHelper.showSnack(context, '$label disalin ke clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final status = _OrdersScreenState._safeStr(
      ord['order_status'],
      fallback: 'pending',
    ).toLowerCase();
    final bannerColor = _OrdersScreenState._statusColors[status] ?? primaryBlue;
    final invoiceCode = _OrdersScreenState._safeStr(
      ord['invoice_code'],
      fallback: '-',
    );
    final trackingNumber = _OrdersScreenState._safeStr(
      ord['tracking_number'],
    ).trim();
    final shippingMethod = _OrdersScreenState._firstNonEmpty(ord, const [
      'shipping_method',
      'courier',
    ], fallback: 'REGULAR');
    final shippingAddress = _OrdersScreenState._firstNonEmpty(ord, const [
      'shipping_address',
      'address',
      'buyer_address',
    ], fallback: 'Alamat pengiriman belum tercantum');
    final recipientName = _OrdersScreenState._firstNonEmpty(ord, const [
      'recipient_name',
      'buyer_name',
      'customer_name',
    ], fallback: '');
    final recipientPhone = _OrdersScreenState._firstNonEmpty(ord, const [
      'recipient_phone',
      'buyer_phone',
      'phone',
    ], fallback: '');
    final orderNote = _OrdersScreenState._firstNonEmpty(ord, const [
      'note',
      'buyer_note',
      'shipping_note',
    ], fallback: '');
    final paymentMethod = _OrdersScreenState._firstNonEmpty(ord, const [
      'payment_method',
    ], fallback: '-');
    final paymentStatus = _OrdersScreenState._firstNonEmpty(ord, const [
      'payment_status',
    ], fallback: 'unpaid');
    final createdAt = _OrdersScreenState._firstNonEmpty(ord, const [
      'created_at',
      'order_date',
    ], fallback: '');

    final shopMap = _OrdersScreenState._asStringMap(ord['shop']);
    final shopName = _OrdersScreenState._firstNonEmpty(shopMap, const [
      'shop_name',
      'name',
    ], fallback: 'Toko BeliTine');
    final shopCity = _OrdersScreenState._firstNonEmpty(shopMap, const [
      'city',
      'address',
    ], fallback: '');

    final editable = widget.orderId > 0 && _OrdersScreenState.canEditOrder(ord);
    final cancellable =
        widget.orderId > 0 && _OrdersScreenState.canCancelOrder(ord);
    final showPayMidtrans =
        paymentMethod.toUpperCase() == 'MIDTRANS' &&
        paymentStatus.toLowerCase() == 'unpaid' &&
        ord['snap_token'] != null;

    var itemsSubtotal = 0.0;
    final itemTiles = <Widget>[];
    _OrdersScreenState._forEachItem(ord['items'], (it) {
      final itemMap = _OrdersScreenState._asStringMap(it);
      final prodMap = _OrdersScreenState._asStringMap(itemMap['product']);
      final qty = _OrdersScreenState._safeInt(itemMap['qty'], fallback: 1);
      final price = _OrdersScreenState._safeDouble(
        itemMap['price'] ?? prodMap['price'],
      );
      final lineTotal = price * qty;
      itemsSubtotal += lineTotal;

      final prodName = _OrdersScreenState._firstNonEmpty(
        prodMap,
        const ['name', 'title'],
        fallback: _OrdersScreenState._firstNonEmpty(itemMap, const [
          'product_name',
          'name',
        ], fallback: 'Produk'),
      );
      final prodDesc = _OrdersScreenState._firstNonEmpty(
        prodMap,
        const ['description', 'desc', 'detail'],
        fallback: _OrdersScreenState._firstNonEmpty(itemMap, const [
          'description',
          'desc',
          'note',
        ], fallback: ''),
      );
      final rawImg = _OrdersScreenState._firstNonEmpty(
        prodMap,
        const ['image', 'image_url', 'thumbnail', 'photo'],
        fallback: _OrdersScreenState._firstNonEmpty(itemMap, const [
          'product_image',
          'image',
          'image_url',
          'thumbnail',
        ], fallback: ''),
      );
      final imgUrl = rawImg.isEmpty ? '' : ApiService.imageUrl(rawImg);

      itemTiles.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: imgUrl.isEmpty
                    ? Container(
                        width: 66,
                        height: 66,
                        color: softBlueBg,
                        child: const Icon(
                          Icons.shopping_bag_outlined,
                          color: primaryBlue,
                        ),
                      )
                    : Image.network(
                        imgUrl,
                        width: 66,
                        height: 66,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 66,
                          height: 66,
                          color: softBlueBg,
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            color: textGrey,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prodName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    if (prodDesc.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        prodDesc,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: textGrey,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '×$qty • ${AppHelper.formatRupiah(price)}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          AppHelper.formatRupiah(lineTotal),
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: textDark,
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
      );
    });

    final shippingCost = _OrdersScreenState._safeDouble(ord['shipping_cost']);
    final rawTotal = _OrdersScreenState._safeDouble(ord['total_price']);
    final displayTotal = rawTotal > 0.0
        ? rawTotal
        : (itemsSubtotal + shippingCost);
    final displaySubtotal = itemsSubtotal > 0.0
        ? itemsSubtotal
        : (displayTotal > shippingCost
              ? displayTotal - shippingCost
              : displayTotal);

    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: Text(
          'Detail Pesanan',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textDark,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _reloadCurrentOrder,
            icon: const Icon(Icons.refresh_rounded, color: textDark),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reloadCurrentOrder,
        color: primaryBlue,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: bannerColor,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _OrdersScreenState._statusTitle(status),
                          style: GoogleFonts.poppins(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _OrdersScreenState._statusSubtitle(status, ord),
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            height: 1.35,
                            color: Colors.white.withValues(alpha: 0.94),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _sectionCard(
              title: 'Informasi Pengiriman',
              icon: Icons.location_on_outlined,
              trailing: editable
                  ? TextButton.icon(
                      onPressed: isBusy
                          ? null
                          : () async {
                              setState(() => isBusy = true);
                              final ok = await widget.onEditOrder(ord);
                              if (mounted) setState(() => isBusy = false);
                              if (ok) await _reloadCurrentOrder();
                            },
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: Text(
                        'Ubah',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoRow('Layanan', shippingMethod),
                  if (trackingNumber.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'No. Resi',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: textGrey,
                          ),
                        ),
                        InkWell(
                          onTap: () => _copyValue('No. Resi', trackingNumber),
                          child: Row(
                            children: [
                              Text(
                                trackingNumber,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: primaryBlue,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.copy_rounded,
                                size: 14,
                                color: primaryBlue,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 18, color: Color(0xFFF1F5F9)),
                  if (recipientName.isNotEmpty ||
                      recipientPhone.isNotEmpty) ...[
                    Text(
                      [
                        if (recipientName.isNotEmpty) recipientName,
                        if (recipientPhone.isNotEmpty) recipientPhone,
                      ].join(' • '),
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                  Text(
                    shippingAddress,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      height: 1.4,
                      color: textDark,
                    ),
                  ),
                  if (orderNote.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: bgWhite,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Catatan: $orderNote',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: textGrey,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _sectionCard(
              title: shopName,
              subtitle: shopCity.isNotEmpty ? shopCity : null,
              icon: Icons.storefront_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: itemTiles.isEmpty
                    ? [
                        Text(
                          'Detail item produk tidak tersedia.',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: textGrey,
                          ),
                        ),
                      ]
                    : itemTiles,
              ),
            ),
            const SizedBox(height: 14),
            _sectionCard(
              title: 'Rincian Pembayaran',
              icon: Icons.payments_outlined,
              child: Column(
                children: [
                  _infoRow(
                    'No. Invoice',
                    invoiceCode,
                    onTap: () => _copyValue('No. Invoice', invoiceCode),
                  ),
                  const SizedBox(height: 6),
                  _infoRow(
                    'Metode Pembayaran',
                    '$paymentMethod (${paymentStatus.toUpperCase()})',
                  ),
                  if (createdAt.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _infoRow('Waktu Pesanan', createdAt),
                  ],
                  const Divider(height: 18, color: Color(0xFFF1F5F9)),
                  _infoRow(
                    'Subtotal Produk',
                    AppHelper.formatRupiah(displaySubtotal),
                  ),
                  const SizedBox(height: 6),
                  _infoRow(
                    'Ongkos Kirim',
                    shippingCost > 0
                        ? AppHelper.formatRupiah(shippingCost)
                        : 'Rp0',
                  ),
                  const Divider(height: 18, color: Color(0xFFF1F5F9)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Pembayaran',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textDark,
                        ),
                      ),
                      Text(
                        AppHelper.formatRupiah(displayTotal),
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: primaryBlue,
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
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: cardBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (showPayMidtrans)
                ElevatedButton(
                  onPressed: isBusy
                      ? null
                      : () async {
                          final snapUrl =
                              'https://app.sandbox.midtrans.com/snap/v2/vtweb/${ord['snap_token']}';
                          await widget.onPayMidtrans(snapUrl);
                          await _reloadCurrentOrder();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Bayar Sekarang',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              if (editable)
                OutlinedButton.icon(
                  onPressed: isBusy
                      ? null
                      : () async {
                          setState(() => isBusy = true);
                          final ok = await widget.onEditOrder(ord);
                          if (mounted) setState(() => isBusy = false);
                          if (ok) await _reloadCurrentOrder();
                        },
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(
                    'Edit Pesanan',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryBlue,
                    side: const BorderSide(color: primaryBlue),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              if (cancellable)
                OutlinedButton(
                  onPressed: isBusy
                      ? null
                      : () async {
                          setState(() => isBusy = true);
                          final ok = await widget.onCancelOrder(
                            widget.orderId,
                            invoiceCode,
                          );
                          if (mounted) setState(() => isBusy = false);
                          if (ok) await _reloadCurrentOrder();
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEF4444),
                    side: const BorderSide(color: Color(0xFFEF4444)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Batalkan',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              if (status == 'shipped' && widget.orderId > 0)
                ElevatedButton(
                  onPressed: isBusy
                      ? null
                      : () async {
                          setState(() => isBusy = true);
                          final ok = await widget.onCompleteOrder(
                            widget.orderId,
                          );
                          if (mounted) setState(() => isBusy = false);
                          if (ok) await _reloadCurrentOrder();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Pesanan Diterima',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    String? subtitle,
    required IconData icon,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: textGrey,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const Divider(height: 18, color: Color(0xFFF1F5F9)),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {VoidCallback? onTap}) {
    final valueWidget = Text(
      value,
      textAlign: TextAlign.right,
      style: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: onTap != null ? primaryBlue : textDark,
      ),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.poppins(fontSize: 12, color: textGrey)),
        const SizedBox(width: 12),
        Flexible(
          child: onTap == null
              ? valueWidget
              : InkWell(
                  onTap: onTap,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: valueWidget),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.copy_rounded,
                        size: 13,
                        color: primaryBlue,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
