import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import 'address_book_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final double subtotal;
  final List<dynamic>? selectedCartIds;
  const CheckoutScreen({
    super.key,
    required this.subtotal,
    this.selectedCartIds,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color pageBg = Color(0xFFF3F4F6);
  static const Color textGrey = Color(0xFF64748B);

  bool isLoading = true;
  bool isSubmitting = false;
  final TextEditingController _buyerNoteController = TextEditingController();

  List addresses = [];
  dynamic selectedAddress;

  List cartItems = [];
  double totalBelanja = 0;

  String paymentMethod = 'COD';
  String shippingTier = 'REGULAR';
  double shippingCost = 0;
  double distanceKm = 0;

  @override
  void initState() {
    super.initState();
    _loadCheckoutData();
  }

  @override
  void dispose() {
    _buyerNoteController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  List<dynamic> _responseList(dynamic response) {
    if (response is! Map || response['data'] is! List) {
      return <dynamic>[];
    }
    return List<dynamic>.from(response['data'] as List);
  }

  bool _isDefaultAddress(dynamic value) {
    return value == true || value == 1 || value?.toString() == '1';
  }

  Future<void> _loadCheckoutData() async {
    setState(() => isLoading = true);
    try {
      final resAddr = await ApiService.getAddresses();
      if (resAddr is Map && resAddr['status'] == true) {
        addresses = _responseList(resAddr);
        if (addresses.isNotEmpty) {
          selectedAddress = addresses.firstWhere(
            (address) => _isDefaultAddress(_asMap(address)['is_default']),
            orElse: () => addresses.first,
          );
        }
      }

      final resCart = await ApiService.getCart();
      if (resCart is Map && resCart['status'] == true) {
        final rawItems = _responseList(resCart);
        if (widget.selectedCartIds != null &&
            widget.selectedCartIds!.isNotEmpty) {
          cartItems = rawItems
              .where(
                (item) => widget.selectedCartIds!.any(
                  (id) => id.toString() == _asMap(item)['id']?.toString(),
                ),
              )
              .toList();
        } else {
          cartItems = rawItems;
        }
        _hitungTotalBelanja();
      }

      await _hitungOngkir();
    } catch (e) {
      debugPrint("Error load: $e");
    }
    if (mounted) setState(() => isLoading = false);
  }

  void _hitungTotalBelanja() {
    double total = 0;
    for (var item in cartItems) {
      final cart = _asMap(item);
      final product = _asMap(cart['product']);
      final price = double.tryParse(product['price']?.toString() ?? '') ?? 0;
      final qty = int.tryParse(cart['qty']?.toString() ?? '') ?? 1;
      total += (price * qty);
    }
    totalBelanja = total;
  }

  Future<void> _hitungOngkir() async {
    if (selectedAddress == null || cartItems.isEmpty) return;

    final firstCart = _asMap(cartItems.first);
    final product = _asMap(firstCart['product']);
    final shopId = int.tryParse(
      _asMap(product['shop'])['id']?.toString() ?? '',
    );
    if (shopId == null) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          'Data toko produk tidak tersedia, silakan muat ulang keranjang',
          isError: true,
        );
      }
      return;
    }

    final address = _asMap(selectedAddress);
    final lat = double.tryParse(address['latitude']?.toString() ?? '');
    final lng = double.tryParse(address['longitude']?.toString() ?? '');

    if (lat == null || lng == null) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          'Alamat belum memiliki titik peta',
          isError: true,
        );
      }
      return;
    }

    final res = await ApiService.estimateShipping(
      shopId: shopId,
      buyerLat: lat,
      buyerLng: lng,
      tier: shippingTier,
    );

    final data = res is Map ? _asMap(res['data']) : <String, dynamic>{};
    if (res is Map && res['status'] == true && data.isNotEmpty) {
      final cost = double.tryParse(data['shipping_cost']?.toString() ?? '');
      final distance = double.tryParse(data['distance_km']?.toString() ?? '');
      if (cost == null || distance == null) {
        if (mounted) {
          AppHelper.showSnack(
            context,
            'Respons ongkir dari server tidak valid',
            isError: true,
          );
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        shippingCost = cost;
        distanceKm = distance;
      });
    } else {
      if (!mounted) return;
      setState(() {
        shippingCost = 0;
        distanceKm = 0;
      });
      if (mounted) {
        AppHelper.showSnack(
          context,
          res is Map
              ? res['message'] ?? 'Gagal hitung ongkir'
              : 'Gagal hitung ongkir',
          isError: true,
        );
      }
    }
  }

  Future<void> _updateQty(int index, int newQty) async {
    if (newQty <= 0) return;

    // Simpan state lama untuk rollback jika error
    final cart = _asMap(cartItems[index]);
    final oldQty = cart['qty'];

    setState(() {
      cart['qty'] = newQty;
      _hitungTotalBelanja();
    });

    final cartId = int.tryParse(cart['id']?.toString() ?? '');
    if (cartId == null) {
      if (!mounted) return;
      setState(() {
        cart['qty'] = oldQty;
        _hitungTotalBelanja();
      });
      AppHelper.showSnack(context, 'ID keranjang tidak valid', isError: true);
      return;
    }
    final res = await ApiService.updateCartQty(cartId, newQty);

    if (res is! Map || res['status'] != true) {
      // Rollback
      if (mounted) {
        setState(() {
          cart['qty'] = oldQty;
          _hitungTotalBelanja();
        });
        AppHelper.showSnack(
          context,
          res is Map
              ? res['message'] ?? 'Stok tidak mencukupi'
              : 'Stok tidak mencukupi',
          isError: true,
        );
      }
    }
  }

  Future<void> _submitCheckout() async {
    if (selectedAddress == null) {
      AppHelper.showSnack(context, 'Pilih alamat pengiriman', isError: true);
      return;
    }
    if (cartItems.isEmpty) {
      AppHelper.showSnack(
        context,
        'Tidak ada produk yang dipilih',
        isError: true,
      );
      return;
    }

    setState(() => isSubmitting = true);

    // Kumpulkan cart_ids terbaru
    final currentCartIds = cartItems
        .map((item) => _asMap(item)['id'])
        .where((id) => id != null)
        .toList();

    final address = _asMap(selectedAddress);
    final lat = double.tryParse(address['latitude']?.toString() ?? '');
    final lng = double.tryParse(address['longitude']?.toString() ?? '');
    final res = await ApiService.checkout(
      paymentMethod: paymentMethod,
      addressId: int.tryParse(address['id']?.toString() ?? ''),
      shippingTier: shippingTier,
      shippingMethod: shippingTier,
      shippingCost: shippingCost,
      shippingAddress: address['address']?.toString(),
      buyerNote: _buyerNoteController.text.trim(),
      buyerLatitude: lat,
      buyerLongitude: lng,
      cartIds: currentCartIds,
    );

    if (!mounted) return;
    setState(() => isSubmitting = false);

    if (res is Map && res['status'] == true) {
      final data = res['data'];
      final snapUrl = data is Map
          ? data['snap_url']?.toString() ?? data['payment_url']?.toString()
          : null;
      if (paymentMethod == 'MIDTRANS' &&
          snapUrl != null &&
          snapUrl.isNotEmpty) {
        await launchUrl(
          Uri.parse(snapUrl),
          mode: LaunchMode.externalApplication,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } else {
      AppHelper.showSnack(
        context,
        res is Map ? res['message'] ?? 'Checkout gagal' : 'Checkout gagal',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: primaryBlue)),
      );
    }

    final selectedAddressMap = _asMap(selectedAddress);

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: Text(
          'Checkout',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- ALAMAT ---
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              leading: const Icon(Icons.location_on, color: primaryBlue),
              title: Text(
                selectedAddress != null
                    ? selectedAddressMap['label']?.toString() ?? 'Alamat'
                    : 'Pilih Alamat',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                selectedAddress != null
                    ? selectedAddressMap['address']?.toString() ?? ''
                    : 'Belum ada alamat',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final selected = await Navigator.push<dynamic>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const AddressBookScreen(allowSelection: true),
                  ),
                );
                if (!mounted) return;
                if (selected is Map) {
                  setState(() {
                    selectedAddress = _asMap(selected);
                  });
                  await _hitungOngkir();
                } else if (selected == true) {
                  await _loadCheckoutData();
                }
              },
            ),
          ),
          const SizedBox(height: 16),

          // --- LIST PRODUK & QTY ---
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Daftar Produk',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  ...List.generate(cartItems.length, (index) {
                    final item = _asMap(cartItems[index]);
                    final prod = _asMap(item['product']);
                    final qty =
                        int.tryParse(item['qty']?.toString() ?? '') ?? 1;
                    final price =
                        double.tryParse(prod['price']?.toString() ?? '') ?? 0;
                    final imgUrl = ApiService.imageUrl(
                      prod['image']?.toString(),
                    );

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              imgUrl,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 60,
                                height: 60,
                                color: Colors.grey.shade200,
                                child: const Icon(Icons.image),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  prod['name']?.toString() ?? 'Produk',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppHelper.formatRupiah(price),
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    color: primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // TOMBOL + / -
                          Row(
                            children: [
                              InkWell(
                                onTap: qty > 1
                                    ? () => _updateQty(index, qty - 1)
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(Icons.remove, size: 16),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                child: Text(
                                  '$qty',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => _updateQty(index, qty + 1),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    border: Border.all(color: primaryBlue),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(
                                    Icons.add,
                                    size: 16,
                                    color: primaryBlue,
                                  ),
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
          ),
          const SizedBox(height: 16),

          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _buyerNoteController,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Catatan untuk Penjual (Opsional)',
                  hintText: 'Contoh: Tolong bungkus dengan aman',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // --- PENGIRIMAN ---
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Opsi Pengiriman',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Jarak: ${distanceKm.toStringAsFixed(1)} km',
                        style: GoogleFonts.poppins(
                          color: textGrey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  RadioGroup<String>(
                    groupValue: shippingTier,
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => shippingTier = value);
                      _hitungOngkir();
                    },
                    child: Column(
                      children: [
                        RadioListTile<String>(
                          title: const Text('Reguler'),
                          subtitle: Text(AppHelper.formatRupiah(shippingCost)),
                          value: 'REGULAR',
                          contentPadding: EdgeInsets.zero,
                        ),
                        RadioListTile<String>(
                          title: const Text('Kargo'),
                          subtitle: Text(AppHelper.formatRupiah(shippingCost)),
                          value: 'CARGO',
                          contentPadding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // --- PEMBAYARAN ---
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                RadioGroup<String>(
                  groupValue: paymentMethod,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => paymentMethod = value);
                  },
                  child: Column(
                    children: [
                      RadioListTile<String>(
                        title: const Text('COD (Bayar di Tempat)'),
                        value: 'COD',
                      ),
                      RadioListTile<String>(
                        title: const Text('Midtrans (QRIS/VA)'),
                        value: 'MIDTRANS',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.black12)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Total Tagihan',
                  style: GoogleFonts.poppins(color: textGrey, fontSize: 12),
                ),
                Text(
                  AppHelper.formatRupiah(totalBelanja + shippingCost),
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: primaryBlue,
                  ),
                ),
              ],
            ),
            ElevatedButton(
              onPressed: isSubmitting ? null : _submitCheckout,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Buat Pesanan',
                      style: TextStyle(color: Colors.white),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
