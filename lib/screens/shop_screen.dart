import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import '../utils/app_motion.dart';
import 'map_picker_screen.dart';
import 'order_details_screen.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  dynamic myShop;
  List incomingOrders = [];
  bool isLoading = true;
  bool _isEditingShop = false;
  bool _isSavingShop = false;
  double _withdrawnAmount = 0;
  final Set<int> _updatingOrderIds = {};
  String _selectedOrderFilter = 'active';
  DateTimeRange? _orderDateRange;
  double? _shopLatitude;
  double? _shopLongitude;
  final _shopMapKey = GlobalKey<InlineMapPickerState>();
  Timer? _shopMapSearchTimer;
  bool _isApplyingShopMapLocation = false;

  // 0 = Ringkasan Utama, 1 = Daftar Produk, 2 = Daftar Pesanan, 3 = Keuangan
  int _activeSection = 0;

  // Controller Form Buka Toko
  final _shopNameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _addressDetailCtrl = TextEditingController();

  // State untuk Wilayah
  List<dynamic> _provinces = [];
  List<dynamic> _regencies = [];
  List<dynamic> _districts = [];

  String? _selectedProvinceId;
  String? _selectedProvinceName;
  String? _selectedRegencyId;
  String? _selectedRegencyName;
  String? _selectedDistrictId;
  String? _selectedDistrictName;

  bool _isLoadingProvinces = true;
  bool _isLoadingRegencies = false;
  bool _isLoadingDistricts = false;

  // Palet Warna Clean Biru-Putih BeliTine
  static const Color primaryBlue = AppColors.primaryBlue;
  static const Color softBlueBg = AppColors.softBlue;
  static const Color surfaceCanvas = AppColors.pageBackground;
  static const Color cardSurface = Colors.white;
  static const Color fieldFill = Color(0xFFF3F4F6);
  static const Color hairline = Color(0xFFE5E7EB);
  static const Color inkPrimary = Color(0xFF111827);
  static const Color inkSecondary = Color(0xFF6B7280);
  static const Color dangerRed = Color(0xFFDC2626);

  @override
  void initState() {
    super.initState();
    _addressDetailCtrl.addListener(_scheduleShopMapSync);
    _loadShopData();
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _descCtrl.dispose();
    _shopMapSearchTimer?.cancel();
    _addressDetailCtrl.removeListener(_scheduleShopMapSync);
    _addressDetailCtrl.dispose();
    super.dispose();
  }

  void _scheduleShopMapSync() {
    if (_isApplyingShopMapLocation) return;
    _shopMapSearchTimer?.cancel();
    _shopMapKey.currentState?.cancelAddressSearch();
    if (_shopLatitude != null || _shopLongitude != null) {
      setState(() {
        _shopLatitude = null;
        _shopLongitude = null;
      });
    }
    final query = [
      _addressDetailCtrl.text.trim(),
      _selectedDistrictName,
      _selectedRegencyName,
      _selectedProvinceName,
      'Indonesia',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    if (query.length < 10) return;
    final districtQuery = [
      _selectedDistrictName,
      _selectedRegencyName,
      _selectedProvinceName,
      'Indonesia',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    final cityQuery = [
      _selectedRegencyName,
      _selectedProvinceName,
      'Indonesia',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    _shopMapSearchTimer = Timer(const Duration(milliseconds: 1200), () {
      _shopMapKey.currentState?.searchAddress(
        query,
        fallbackQueries: [
          districtQuery,
          cityQuery,
        ].where((candidate) => candidate.toLowerCase() != 'indonesia').toList(),
      );
    });
  }

  void _onShopMapAddressSearched(MapLocation location) {
    setState(() {
      _shopLatitude = location.isApproximate ? null : location.latitude;
      _shopLongitude = location.isApproximate ? null : location.longitude;
    });
  }

  String _normalizeShopRegion(String value) {
    return value
        .toLowerCase()
        .replaceFirst(RegExp(r'^(kabupaten|kota|kecamatan)\s+'), '')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  Map<String, dynamic>? _findItemByName(List<dynamic> list, String? name) {
    if (name == null || name.trim().isEmpty) return null;
    final normalized = _normalizeShopRegion(name);
    for (final item in list) {
      if (item is Map<String, dynamic> &&
          _normalizeShopRegion(item['name']?.toString() ?? '') == normalized) {
        return item;
      }
      if (item is Map &&
          _normalizeShopRegion(item['name']?.toString() ?? '') == normalized) {
        return item.map((key, value) => MapEntry(key.toString(), value));
      }
    }
    return null;
  }

  Future<void> _applyShopMapLocation(
    MapLocation location, {
    bool overwriteAddress = true,
  }) async {
    _isApplyingShopMapLocation = true;
    setState(() {
      _shopLatitude = location.latitude;
      _shopLongitude = location.longitude;
      if (overwriteAddress && location.address.isNotEmpty) {
        _addressDetailCtrl.text = location.detailAddress ?? location.address;
      }
    });
    _isApplyingShopMapLocation = false;

    try {
      if (_provinces.isEmpty) await _fetchProvinces();
      if (!mounted) return;
      final province = _findItemByName(_provinces, location.province);
      final provinceId = province?['id']?.toString();
      if (provinceId == null) {
        throw Exception(
          'Provinsi dari peta tidak ditemukan. Pilih wilayah secara manual.',
        );
      }

      setState(() {
        _selectedProvinceId = provinceId;
        _selectedProvinceName = province?['name']?.toString();
      });
      await _fetchRegencies(provinceId);
      if (!mounted) return;
      final regency = _findItemByName(_regencies, location.city);
      final regencyId = regency?['id']?.toString();
      if (regencyId == null) {
        throw Exception(
          'Kabupaten/kota dari peta tidak ditemukan. Pilih wilayah secara manual.',
        );
      }

      setState(() {
        _selectedRegencyId = regencyId;
        _selectedRegencyName = regency?['name']?.toString();
      });
      await _fetchDistricts(regencyId);
      if (!mounted) return;
      final district = _findItemByName(_districts, location.district);
      if (district == null) {
        throw Exception(
          'Kecamatan dari peta tidak ditemukan. Pilih wilayah secara manual.',
        );
      }
      setState(() {
        _selectedDistrictId = district['id']?.toString();
        _selectedDistrictName = district['name']?.toString();
      });
    } catch (error) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          error.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  Future<void> _enterShopEdit() async {
    _isApplyingShopMapLocation = true;
    setState(() {
      _isEditingShop = true;
      _shopNameCtrl.text = myShop['shop_name']?.toString() ?? '';
      _descCtrl.text = myShop['description']?.toString() ?? '';
      _addressDetailCtrl.text = myShop['address']?.toString() ?? '';
      _shopLatitude = double.tryParse(myShop['latitude']?.toString() ?? '');
      _shopLongitude = double.tryParse(myShop['longitude']?.toString() ?? '');
      _selectedProvinceId = null;
      _selectedRegencyId = null;
      _selectedDistrictId = null;
      _selectedProvinceName = null;
      _selectedRegencyName = null;
      _selectedDistrictName = null;
    });
    _isApplyingShopMapLocation = false;
    await _fetchProvinces();
    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (_shopLatitude == null || _shopLongitude == null) return;
    try {
      final location = await _shopMapKey.currentState?.resolveCurrentPoint();
      if (location != null && mounted) {
        await _applyShopMapLocation(location, overwriteAddress: false);
      }
    } catch (error) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          'Lokasi toko lama tidak dapat dibaca: '
          '${error.toString().replaceFirst('Exception: ', '')}',
          isError: true,
        );
      }
    }
  }

  double _toDouble(dynamic val) {
    if (val == null) return 0;
    if (val is num) return val.toDouble();
    final cleaned = val.toString().replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  double _sellerPayoutForOrder(Map<dynamic, dynamic> order) {
    final payout = order['seller_payout_amount'];
    if (payout != null) return _toDouble(payout);

    final itemAmountPaid =
        _toDouble(order['total_price']) - _toDouble(order['shipping_cost']);
    final payoutFallback =
        itemAmountPaid - _toDouble(order['admin_commission_total']);
    return payoutFallback > 0 ? payoutFallback : 0;
  }

  // Total nilai pesanan yang masih berjalan (non-batal dan belum completed)
  double _calculateOngoingRevenue() {
    double total = 0;
    for (final ord in incomingOrders) {
      if (ord is! Map) continue;
      final status = (ord['order_status'] ?? '').toString().toLowerCase();
      if (status == 'cancelled' || status == 'completed') continue;
      total += _sellerPayoutForOrder(ord);
    }
    return total;
  }

  // Total nilai pesanan yang sudah selesai ('completed')
  double _calculateCompletedRevenue() {
    double total = 0;
    for (final ord in incomingOrders) {
      if (ord is! Map) continue;
      final status = (ord['order_status'] ?? '').toString().toLowerCase();
      if (status == 'completed') {
        total += _sellerPayoutForOrder(ord);
      }
    }
    return total;
  }

  // Dana selesai yang tersedia setelah dikurangi penarikan lokal
  double _calculateAvailableBalance() {
    final available = _calculateCompletedRevenue() - _withdrawnAmount;
    return available < 0 ? 0 : available;
  }

  Future<void> _openWithdrawDialog() async {
    final available = _calculateAvailableBalance();
    if (available <= 0) {
      AppHelper.showSnack(
        context,
        'Belum ada dana selesai yang bisa ditarik.',
        isError: true,
      );
      return;
    }

    final amountCtrl = TextEditingController(text: '${available.round()}');
    final bankCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Tarik Dana Toko',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: inkPrimary,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saldo Selesai Tersedia: ${AppHelper.formatRupiah(available)}',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: primaryBlue,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bankCtrl,
                decoration: _buildDialogDecoration(
                  'Tujuan (Bank / E-Wallet & No. Rek)',
                  Icons.account_balance_outlined,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: _buildDialogDecoration(
                  'Nominal Penarikan (Rp)',
                  Icons.payments_outlined,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(
                  color: inkSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final reqAmount = _toDouble(amountCtrl.text.trim());
                if (bankCtrl.text.trim().isEmpty || reqAmount <= 0) {
                  AppHelper.showSnack(
                    context,
                    'Isi tujuan rekening dan nominal yang valid.',
                    isError: true,
                  );
                  return;
                }
                if (reqAmount > available) {
                  AppHelper.showSnack(
                    context,
                    'Nominal melebihi saldo tersedia.',
                    isError: true,
                  );
                  return;
                }
                setState(() => _withdrawnAmount += reqAmount);
                Navigator.pop(ctx);
                AppHelper.showSnack(
                  context,
                  'Permintaan tarik dana ${AppHelper.formatRupiah(reqAmount)} dicatat.',
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Ajukan',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );

    amountCtrl.dispose();
    bankCtrl.dispose();
  }

  Future<void> _loadShopData() async {
    setState(() => isLoading = true);
    try {
      final res = await ApiService.getMyShop();
      if (!mounted) return;

      if (res is Map && res['status'] == true && res['data'] != null) {
        final shop = res['data'];
        final ordersRes = _canUseShopFeatures(shop)
            ? await ApiService.getIncomingOrders()
            : null;
        if (!mounted) return;
        setState(() {
          myShop = shop;
          incomingOrders = ordersRes is List ? ordersRes : [];
        });
      } else {
        setState(() {
          myShop = null;
          incomingOrders = [];
        });
        if (_provinces.isEmpty) _fetchProvinces();
      }
    } catch (e) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          'Gagal memuat data toko: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  bool _canUseShopFeatures(dynamic shop) {
    if (shop is! Map ||
        (shop['approval_status'] ?? '').toString().toLowerCase() !=
            'approved') {
      return false;
    }
    final active = shop['is_active'];
    return active == true ||
        active == 1 ||
        active?.toString().toLowerCase() == '1' ||
        active?.toString().toLowerCase() == 'true';
  }

  Widget _buildShopApprovalStatus() {
    final approvalStatus = (myShop['approval_status'] ?? 'pending')
        .toString()
        .toLowerCase();
    final isRejected = approvalStatus == 'rejected';
    final isApprovedButDisabled = approvalStatus == 'approved';
    final title = isRejected
        ? 'Pengajuan toko ditolak'
        : isApprovedButDisabled
        ? 'Toko sedang dinonaktifkan'
        : 'Toko belum diaktifkan';
    final message = isRejected
        ? 'Toko belum dapat menggunakan fitur penjual. Hubungi admin untuk informasi atau tindak lanjut pengajuan.'
        : isApprovedButDisabled
        ? 'Admin menonaktifkan toko ini sementara. Fitur produk, pesanan, dan keuangan tidak dapat digunakan saat toko nonaktif.'
        : 'Pengajuan toko sedang menunggu persetujuan admin. Fitur produk, pesanan, dan keuangan akan terbuka setelah toko disetujui.';
    final reason = myShop['rejection_reason']?.toString().trim() ?? '';
    final statusColor = isRejected ? dangerRed : primaryBlue;

    return Scaffold(
      backgroundColor: surfaceCanvas,
      appBar: AppBar(
        backgroundColor: cardSurface,
        surfaceTintColor: cardSurface,
        title: Text(
          'Toko Saya',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: inkPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Periksa status terbaru',
            onPressed: isLoading ? null : _loadShopData,
            icon: const Icon(Icons.refresh_rounded, color: primaryBlue),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 430),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: hairline),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isRejected
                        ? Icons.store_mall_directory_outlined
                        : Icons.pending_actions_rounded,
                    color: statusColor,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    height: 1.5,
                    color: inkSecondary,
                  ),
                ),
                if (isRejected && reason.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Alasan: $reason',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: dangerRed,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: isLoading ? null : _loadShopData,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Periksa Status'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // API WILAYAH INDONESIA
  // ==========================================
  Future<List<dynamic>> _getRegionItems(String path) async {
    final response = await http
        .get(
          Uri.parse('https://www.emsifa.com/api-wilayah-indonesia/api/$path'),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Gagal memuat wilayah (${response.statusCode})');
    }
    final data = jsonDecode(response.body);
    if (data is! List) {
      throw const FormatException('Format data wilayah tidak valid');
    }
    return data;
  }

  Future<void> _fetchProvinces() async {
    setState(() => _isLoadingProvinces = true);
    try {
      final provinces = await _getRegionItems('provinces.json');
      if (mounted) {
        setState(() {
          _provinces = provinces;
          _isLoadingProvinces = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingProvinces = false);
      AppHelper.showSnack(
        context,
        'Gagal memuat provinsi: $error',
        isError: true,
      );
    }
  }

  Future<void> _fetchRegencies(String provinceId) async {
    setState(() {
      _isLoadingRegencies = true;
      _regencies = [];
      _districts = [];
      _selectedRegencyId = null;
      _selectedRegencyName = null;
      _selectedDistrictId = null;
      _selectedDistrictName = null;
    });
    try {
      final regencies = await _getRegionItems('regencies/$provinceId.json');
      if (mounted && _selectedProvinceId == provinceId) {
        setState(() {
          _regencies = regencies;
          _isLoadingRegencies = false;
        });
      }
    } catch (error) {
      if (!mounted || _selectedProvinceId != provinceId) return;
      setState(() => _isLoadingRegencies = false);
      AppHelper.showSnack(
        context,
        'Gagal memuat kabupaten/kota: $error',
        isError: true,
      );
    }
  }

  Future<void> _fetchDistricts(String regencyId) async {
    setState(() {
      _isLoadingDistricts = true;
      _districts = [];
      _selectedDistrictId = null;
      _selectedDistrictName = null;
    });
    try {
      final districts = await _getRegionItems('districts/$regencyId.json');
      if (mounted && _selectedRegencyId == regencyId) {
        setState(() {
          _districts = districts;
          _isLoadingDistricts = false;
        });
      }
    } catch (error) {
      if (!mounted || _selectedRegencyId != regencyId) return;
      setState(() => _isLoadingDistricts = false);
      AppHelper.showSnack(
        context,
        'Gagal memuat kecamatan: $error',
        isError: true,
      );
    }
  }

  Map<String, dynamic>? _findItemById(List<dynamic> list, String id) {
    try {
      final found = list.firstWhere((item) => item['id']?.toString() == id);
      return found is Map<String, dynamic> ? found : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveShop() async {
    if (_shopNameCtrl.text.trim().isEmpty ||
        _selectedRegencyName == null ||
        _addressDetailCtrl.text.trim().isEmpty ||
        _shopLatitude == null ||
        _shopLongitude == null) {
      AppHelper.showSnack(
        context,
        'Lengkapi data toko dan pilih titik lokasi toko di peta',
        isError: true,
      );
      return;
    }

    final addressDetail = _addressDetailCtrl.text.trim();
    final addressLower = addressDetail.toLowerCase();
    final fullAddress = <String>[
      addressDetail,
      if ((_selectedDistrictName ?? '').trim().isNotEmpty &&
          !addressLower.contains(_selectedDistrictName!.toLowerCase()))
        'Kec. $_selectedDistrictName',
      if ((_selectedRegencyName ?? '').trim().isNotEmpty &&
          !addressLower.contains(_selectedRegencyName!.toLowerCase()))
        _selectedRegencyName!.trim(),
      if ((_selectedProvinceName ?? '').trim().isNotEmpty &&
          !addressLower.contains(_selectedProvinceName!.toLowerCase()))
        _selectedProvinceName!.trim(),
    ].join(', ');

    setState(() {
      _isSavingShop = true;
      isLoading = true;
    });
    final res = _isEditingShop
        ? await ApiService.updateShop(
            shopName: _shopNameCtrl.text.trim(),
            city: _selectedRegencyName!,
            address: fullAddress,
            description: _descCtrl.text.trim(),
            latitude: _shopLatitude!,
            longitude: _shopLongitude!,
          )
        : await ApiService.openShop(
            _shopNameCtrl.text.trim(),
            city: _selectedRegencyName!,
            address: fullAddress,
            description: _descCtrl.text.trim(),
            latitude: _shopLatitude,
            longitude: _shopLongitude,
          );
    if (!mounted) return;

    if (res is Map && res['status'] == true) {
      AppHelper.showSnack(
        context,
        _isEditingShop
            ? 'Informasi toko berhasil diperbarui'
            : 'Toko berhasil dibuka!',
      );
      setState(() {
        _isSavingShop = false;
        _isEditingShop = false;
      });
      await _loadShopData();
    } else {
      if (res is Map && res['message'] == 'Anda sudah memiliki toko') {
        AppHelper.showSnack(context, 'Memuat data toko...');
        setState(() {
          _isSavingShop = false;
          _isEditingShop = false;
        });
        await _loadShopData();
      } else {
        setState(() {
          _isSavingShop = false;
          isLoading = false;
        });
        AppHelper.showSnack(
          context,
          res is Map
              ? (res['message']?.toString() ?? 'Gagal membuka toko')
              : 'Gagal membuka toko',
          isError: true,
        );
      }
    }
  }

  Widget _buildShopMapCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tentukan Lokasi Toko',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: inkPrimary,
            ),
          ),
          const SizedBox(height: 12),
          InlineMapPicker(
            key: _shopMapKey,
            initialLatitude: _shopLatitude,
            initialLongitude: _shopLongitude,
            onLocationSelected: (location) => _applyShopMapLocation(location),
            onAddressSearched: _onShopMapAddressSearched,
            onPointChanged: () {
              if (_shopLatitude != null || _shopLongitude != null) {
                setState(() {
                  _shopLatitude = null;
                  _shopLongitude = null;
                });
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildShopEditForm() {
    return Scaffold(
      backgroundColor: surfaceCanvas,
      appBar: AppBar(
        backgroundColor: cardSurface,
        surfaceTintColor: cardSurface,
        title: Text(
          'Edit Toko',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: inkPrimary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => setState(() => _isEditingShop = false),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildShopMapCard(),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Informasi Toko',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _buildModernInput(
                  controller: _shopNameCtrl,
                  label: 'Nama Toko',
                  icon: Icons.storefront_outlined,
                  hint: 'Nama toko',
                ),
                const SizedBox(height: 12),
                _buildModernInput(
                  controller: _descCtrl,
                  label: 'Deskripsi Singkat',
                  icon: Icons.notes_rounded,
                  hint: 'Deskripsi toko',
                  maxLines: 2,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lokasi Toko',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: inkPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _buildModernDropdown(
                  hint: _isLoadingProvinces
                      ? 'Memuat Provinsi...'
                      : 'Pilih Provinsi',
                  icon: Icons.map_outlined,
                  value: _selectedProvinceId,
                  items: _provinces.map((province) {
                    return DropdownMenuItem<String>(
                      value: province['id']?.toString() ?? '',
                      child: Text(
                        province['name']?.toString() ?? '-',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    final selected = _findItemById(_provinces, id);
                    setState(() {
                      _selectedProvinceId = id;
                      _selectedProvinceName = selected?['name']?.toString();
                    });
                    _fetchRegencies(id);
                    _scheduleShopMapSync();
                  },
                ),
                const SizedBox(height: 12),
                _buildModernDropdown(
                  hint: _isLoadingRegencies
                      ? 'Memuat Kabupaten/Kota...'
                      : 'Pilih Kabupaten/Kota',
                  icon: Icons.location_city_outlined,
                  value: _selectedRegencyId,
                  items: _regencies.map((regency) {
                    return DropdownMenuItem<String>(
                      value: regency['id']?.toString() ?? '',
                      child: Text(
                        regency['name']?.toString() ?? '-',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: _selectedProvinceId == null
                      ? null
                      : (id) {
                          if (id == null) return;
                          final selected = _findItemById(_regencies, id);
                          setState(() {
                            _selectedRegencyId = id;
                            _selectedRegencyName = selected?['name']
                                ?.toString();
                          });
                          _fetchDistricts(id);
                          _scheduleShopMapSync();
                        },
                ),
                const SizedBox(height: 12),
                _buildModernDropdown(
                  hint: _isLoadingDistricts
                      ? 'Memuat Kecamatan...'
                      : 'Pilih Kecamatan',
                  icon: Icons.place_outlined,
                  value: _selectedDistrictId,
                  items: _districts.map((district) {
                    return DropdownMenuItem<String>(
                      value: district['id']?.toString() ?? '',
                      child: Text(
                        district['name']?.toString() ?? '-',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: _selectedRegencyId == null
                      ? null
                      : (id) {
                          if (id == null) return;
                          final selected = _findItemById(_districts, id);
                          setState(() {
                            _selectedDistrictId = id;
                            _selectedDistrictName = selected?['name']
                                ?.toString();
                          });
                          _scheduleShopMapSync();
                        },
                ),
                const SizedBox(height: 12),
                _buildModernInput(
                  controller: _addressDetailCtrl,
                  label: 'Detail Alamat',
                  icon: Icons.home_outlined,
                  hint: 'Nama jalan, nomor rumah, patokan',
                  maxLines: 2,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isSavingShop ? null : _saveShop,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isSavingShop
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'Simpan Perubahan',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  String _sellerOrderStatusLabel(Map<dynamic, dynamic> order) {
    final status = (order['order_status'] ?? '').toString().toLowerCase();
    final paymentStatus = (order['payment_status'] ?? '')
        .toString()
        .toLowerCase();
    if (status == 'pending' && paymentStatus == 'unpaid') {
      return 'BELUM BAYAR';
    }

    switch (status) {
      case 'pending':
      case 'paid':
        return 'MENUNGGU DIPROSES';
      case 'packed':
        return 'DIKEMAS';
      case 'shipped':
        return 'DIKIRIM';
      case 'completed':
        return 'SELESAI';
      case 'cancelled':
        return 'DIBATALKAN';
      default:
        return status.isEmpty ? 'STATUS TIDAK DIKETAHUI' : status.toUpperCase();
    }
  }

  List _filteredIncomingOrders() {
    final filtered = incomingOrders.where((rawOrder) {
      if (rawOrder is! Map) return false;
      final status = (rawOrder['order_status'] ?? 'pending')
          .toString()
          .toLowerCase();
      final matchesStatus = switch (_selectedOrderFilter) {
        'active' => ['pending', 'paid', 'packed'].contains(status),
        'shipped' => status == 'shipped',
        'completed' => status == 'completed',
        'cancelled' => status == 'cancelled',
        _ => true,
      };
      if (!matchesStatus) return false;
      if (_orderDateRange == null) return true;
      final createdAt = DateTime.tryParse(
        rawOrder['created_at']?.toString() ?? '',
      )?.toLocal();
      if (createdAt == null) return false;
      final start = DateTime(
        _orderDateRange!.start.year,
        _orderDateRange!.start.month,
        _orderDateRange!.start.day,
      );
      final endExclusive = DateTime(
        _orderDateRange!.end.year,
        _orderDateRange!.end.month,
        _orderDateRange!.end.day + 1,
      );
      return !createdAt.isBefore(start) && createdAt.isBefore(endExclusive);
    }).toList();

    filtered.sort((first, second) {
      final firstStatus = first['order_status']?.toString().toLowerCase();
      final secondStatus = second['order_status']?.toString().toLowerCase();
      if (_selectedOrderFilter == 'all') {
        final firstActive = ['pending', 'paid', 'packed'].contains(firstStatus);
        final secondActive = [
          'pending',
          'paid',
          'packed',
        ].contains(secondStatus);
        if (firstActive != secondActive) return firstActive ? -1 : 1;
      }
      final firstDate = DateTime.tryParse(
        first['created_at']?.toString() ?? '',
      )?.toLocal();
      final secondDate = DateTime.tryParse(
        second['created_at']?.toString() ?? '',
      )?.toLocal();
      if (firstDate == null) return secondDate == null ? 0 : 1;
      if (secondDate == null) return -1;
      return firstDate.compareTo(secondDate);
    });
    return filtered;
  }

  String _orderDateLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _selectOrderDateRange() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _orderDateRange,
    );
    if (selected != null && mounted) {
      setState(() => _orderDateRange = selected);
    }
  }

  Future<void> _openOrderDetails(Map<dynamic, dynamic> rawOrder) async {
    final order = rawOrder.map((key, value) => MapEntry(key.toString(), value));
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailsScreen(
          order: Map<String, dynamic>.from(order),
          role: OrderDetailsRole.seller,
          onSellerStatusUpdate: (status) => _updateStatus(
            int.tryParse('${rawOrder['id'] ?? ''}') ?? 0,
            status,
            refreshOnSuccess: false,
          ),
        ),
      ),
    );
    if (updated == true && mounted) {
      AppHelper.showSnack(context, 'Status pesanan berhasil diperbarui.');
      await _loadShopData();
    }
  }

  Future<bool> _updateStatus(
    int orderId,
    String status, {
    bool refreshOnSuccess = true,
  }) async {
    String? trackingNumber;
    if (status == 'shipped') {
      final trackingController = TextEditingController();
      final trackingFormKey = GlobalKey<FormState>();
      trackingNumber = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Nomor Resi Pengiriman'),
          content: Form(
            key: trackingFormKey,
            child: TextFormField(
              controller: trackingController,
              autofocus: true,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Nomor resi',
                hintText: 'Masukkan nomor resi dari jasa pengiriman',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nomor resi wajib diisi';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (trackingFormKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, trackingController.text.trim());
                }
              },
              child: const Text('Kirim'),
            ),
          ],
        ),
      );
      trackingController.dispose();
      if (trackingNumber == null || !mounted) return false;
    }

    if (!_updatingOrderIds.add(orderId)) return false;
    setState(() {});
    try {
      final res = await ApiService.updateOrderStatus(
        orderId,
        status,
        trackingNumber: trackingNumber,
      );
      if (!mounted) return false;
      if (res is Map && res['status'] == true) {
        if (refreshOnSuccess) {
          AppHelper.showSnack(
            context,
            status == 'packed'
                ? 'Pesanan berhasil diproses dan dikemas.'
                : 'Pesanan berhasil dikirim.',
          );
          await _loadShopData();
        }
        return true;
      } else {
        final message = res is Map && res['message'] != null
            ? res['message'].toString()
            : 'Gagal memperbarui status pesanan.';
        AppHelper.showSnack(context, message, isError: true);
        return false;
      }
    } finally {
      if (mounted) {
        setState(() => _updatingOrderIds.remove(orderId));
      }
    }
  }

  Future<void> _openEditProductDialog(Map<dynamic, dynamic> product) async {
    final int productId = int.tryParse('${product['id'] ?? ''}') ?? 0;
    if (productId == 0) return;

    final nameCtrl = TextEditingController(
      text: product['name']?.toString() ?? '',
    );
    final rawPrice = _toDouble(product['price']).round();
    final priceCtrl = TextEditingController(
      text: rawPrice > 0 ? '$rawPrice' : '${product['price'] ?? ''}',
    );
    final stockCtrl = TextEditingController(
      text: '${int.tryParse('${product['stock'] ?? 0}') ?? 0}',
    );
    final descCtrl = TextEditingController(
      text: product['description']?.toString() ?? '',
    );

    final List cats = await ApiService.getCategories();
    int? catId = int.tryParse('${product['category_id'] ?? ''}');
    if (catId == null && cats.isNotEmpty) {
      catId = int.tryParse('${cats[0]['id'] ?? ''}');
    }

    if (!mounted) return;

    bool savingEdit = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> submitEdit() async {
              if (nameCtrl.text.trim().isEmpty ||
                  priceCtrl.text.trim().isEmpty ||
                  stockCtrl.text.trim().isEmpty) {
                AppHelper.showSnack(
                  context,
                  'Nama, harga, dan stok wajib diisi!',
                  isError: true,
                );
                return;
              }

              setDialogState(() => savingEdit = true);
              try {
                final token = await ApiService.getToken();
                final uri = Uri.parse(
                  '${ApiService.baseUrl}/products/$productId/update',
                );
                final request = http.MultipartRequest('POST', uri);
                request.headers.addAll({
                  'Accept': 'application/json',
                  if (token != null) 'Authorization': 'Bearer $token',
                });
                if (catId != null) {
                  request.fields['category_id'] = catId.toString();
                }
                request.fields['name'] = nameCtrl.text.trim();
                request.fields['price'] = priceCtrl.text.trim();
                request.fields['stock'] = stockCtrl.text.trim();
                request.fields['description'] = descCtrl.text.trim();

                final streamed = await request.send();
                final resp = await http.Response.fromStream(streamed);
                dynamic decoded;
                try {
                  decoded = jsonDecode(resp.body);
                } catch (_) {
                  decoded = null;
                }

                if (!mounted) return;
                if (resp.statusCode >= 200 &&
                    resp.statusCode < 300 &&
                    (decoded is! Map || decoded['status'] != false)) {
                  Navigator.pop(ctx);
                  AppHelper.showSnack(
                    context,
                    'Produk & stok berhasil diperbarui!',
                  );
                  await _loadShopData();
                } else {
                  setDialogState(() => savingEdit = false);
                  AppHelper.showSnack(
                    context,
                    decoded is Map && decoded['message'] != null
                        ? decoded['message'].toString()
                        : 'Gagal menyimpan perubahan produk.',
                    isError: true,
                  );
                }
              } catch (e) {
                if (mounted) {
                  setDialogState(() => savingEdit = false);
                  AppHelper.showSnack(
                    context,
                    'Gagal memperbarui produk: $e',
                    isError: true,
                  );
                }
              }
            }

            return AlertDialog(
              backgroundColor: cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'Edit Barang & Stok',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: inkPrimary,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (cats.isNotEmpty) ...[
                      DropdownButtonFormField<int>(
                        initialValue: catId,
                        isExpanded: true,
                        style: GoogleFonts.poppins(
                          color: inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                        decoration: _buildDialogDecoration(
                          'Kategori',
                          Icons.grid_view_outlined,
                        ),
                        items: cats.map<DropdownMenuItem<int>>((c) {
                          final idVal = int.tryParse('${c['id'] ?? ''}');
                          return DropdownMenuItem<int>(
                            value: idVal,
                            child: Text(c['name']?.toString() ?? '-'),
                          );
                        }).toList(),
                        onChanged: (val) => setDialogState(() => catId = val),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: nameCtrl,
                      style: GoogleFonts.poppins(
                        color: inkPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      decoration: _buildDialogDecoration(
                        'Nama Produk',
                        Icons.shopping_bag_outlined,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            style: GoogleFonts.poppins(
                              color: inkPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            decoration: _buildDialogDecoration(
                              'Harga (Rp)',
                              Icons.payments_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: stockCtrl,
                            keyboardType: TextInputType.number,
                            style: GoogleFonts.poppins(
                              color: inkPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            decoration: _buildDialogDecoration(
                              'Stok',
                              Icons.inventory_2_outlined,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      style: GoogleFonts.poppins(
                        color: inkPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      decoration: _buildDialogDecoration(
                        'Deskripsi',
                        Icons.description_outlined,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: savingEdit ? null : () => Navigator.pop(ctx),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(
                      color: inkSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: savingEdit ? null : submitEdit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: savingEdit
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'Simpan',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    priceCtrl.dispose();
    stockCtrl.dispose();
    descCtrl.dispose();
  }

  InputDecoration _buildDialogDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.poppins(
        color: inkSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Icon(icon, color: primaryBlue, size: 19),
      filled: true,
      fillColor: fieldFill,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryBlue, width: 1.5),
      ),
    );
  }

  void _showShopProfileSheet() {
    final storedAddress = (myShop['address'] ?? '').toString().trim();
    final shopAddress = storedAddress.isNotEmpty
        ? storedAddress
        : (myShop['city'] ?? '-').toString();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cardSurface,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.52,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          expand: false,
          builder: (ctx, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: softBlueBg,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Informasi Toko',
                          style: GoogleFonts.poppins(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _profileDetailItem(
                    'Nama Toko',
                    myShop['shop_name']?.toString() ?? '-',
                  ),
                  const SizedBox(height: 14),
                  _profileDetailItem(
                    'Deskripsi',
                    (myShop['description'] ?? '').toString().trim().isEmpty
                        ? '-'
                        : myShop['description'].toString(),
                  ),
                  const SizedBox(height: 14),
                  _profileDetailItem('Alamat Toko Lengkap', shopAddress),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _profileDetailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: inkSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: inkPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: surfaceCanvas,
        body: Center(child: CircularProgressIndicator(color: primaryBlue)),
      );
    }

    // ==========================================
    // TAMPILAN BUKA TOKO
    // ==========================================
    if (myShop == null) {
      return Scaffold(
        backgroundColor: surfaceCanvas,
        appBar: AppBar(
          backgroundColor: cardSurface,
          surfaceTintColor: cardSurface,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(color: inkPrimary),
          title: Text(
            'Buka Toko',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: inkPrimary,
            ),
          ),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, color: hairline),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildShopMapCard(),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Informasi Toko',
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildModernInput(
                      controller: _shopNameCtrl,
                      label: 'Nama Toko',
                      icon: Icons.storefront_outlined,
                      hint: 'Contoh: BeliTine Studio',
                    ),
                    const SizedBox(height: 12),
                    _buildModernInput(
                      controller: _descCtrl,
                      label: 'Deskripsi Singkat',
                      icon: Icons.notes_rounded,
                      hint: 'Ceritakan produk unggulan tokomu',
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lokasi Pengiriman',
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildModernDropdown(
                      hint: _isLoadingProvinces
                          ? 'Memuat Provinsi...'
                          : 'Pilih Provinsi',
                      icon: Icons.map_outlined,
                      value: _selectedProvinceId,
                      items: _provinces.map((p) {
                        return DropdownMenuItem<String>(
                          value: p['id']?.toString() ?? '',
                          child: Text(
                            p['name']?.toString() ?? '-',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(fontSize: 13.5),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        final selected = _findItemById(_provinces, val);
                        setState(() {
                          _selectedProvinceId = val;
                          _selectedProvinceName = selected?['name']?.toString();
                        });
                        _fetchRegencies(val);
                        _scheduleShopMapSync();
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildModernDropdown(
                      hint: _isLoadingRegencies
                          ? 'Memuat Kabupaten/Kota...'
                          : 'Pilih Kabupaten/Kota',
                      icon: Icons.location_city_outlined,
                      value: _selectedRegencyId,
                      items: _regencies.map((r) {
                        return DropdownMenuItem<String>(
                          value: r['id']?.toString() ?? '',
                          child: Text(
                            r['name']?.toString() ?? '-',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(fontSize: 13.5),
                          ),
                        );
                      }).toList(),
                      onChanged: _selectedProvinceId == null
                          ? null
                          : (val) {
                              if (val == null) return;
                              final selected = _findItemById(_regencies, val);
                              setState(() {
                                _selectedRegencyId = val;
                                _selectedRegencyName = selected?['name']
                                    ?.toString();
                              });
                              _fetchDistricts(val);
                              _scheduleShopMapSync();
                            },
                    ),
                    const SizedBox(height: 12),
                    _buildModernDropdown(
                      hint: _isLoadingDistricts
                          ? 'Memuat Kecamatan...'
                          : 'Pilih Kecamatan',
                      icon: Icons.place_outlined,
                      value: _selectedDistrictId,
                      items: _districts.map((d) {
                        return DropdownMenuItem<String>(
                          value: d['id']?.toString() ?? '',
                          child: Text(
                            d['name']?.toString() ?? '-',
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(fontSize: 13.5),
                          ),
                        );
                      }).toList(),
                      onChanged: _selectedRegencyId == null
                          ? null
                          : (val) {
                              if (val == null) return;
                              final selected = _findItemById(_districts, val);
                              setState(() {
                                _selectedDistrictId = val;
                                _selectedDistrictName = selected?['name']
                                    ?.toString();
                              });
                              _scheduleShopMapSync();
                            },
                    ),
                    const SizedBox(height: 12),
                    _buildModernInput(
                      controller: _addressDetailCtrl,
                      label: 'Detail Alamat',
                      icon: Icons.home_outlined,
                      hint: 'Nama jalan, nomor rumah, patokan',
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSavingShop ? null : _saveShop,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Aktifkan Toko Sekarang',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!_canUseShopFeatures(myShop)) {
      return _buildShopApprovalStatus();
    }

    if (_isEditingShop) return _buildShopEditForm();

    // ==========================================
    // TOKO SAYA (JUDUL TENGAH, TANPA ICON KANAN, MENU RAPAT)
    // ==========================================
    final List myProducts = myShop['products'] is List
        ? myShop['products'] as List
        : [];
    final int needShipCount = incomingOrders
        .where(
          (o) => [
            'pending',
            'paid',
            'packed',
          ].contains((o['order_status'] ?? '').toString().toLowerCase()),
        )
        .length;
    final int cancelledCount = incomingOrders
        .where(
          (o) =>
              (o['order_status'] ?? '').toString().toLowerCase() == 'cancelled',
        )
        .length;
    final int shippedCount = incomingOrders
        .where(
          (o) =>
              (o['order_status'] ?? '').toString().toLowerCase() == 'shipped',
        )
        .length;
    final int completedCount = incomingOrders
        .where(
          (o) =>
              (o['order_status'] ?? '').toString().toLowerCase() == 'completed',
        )
        .length;

    final String shopName = myShop['shop_name']?.toString() ?? 'Toko Saya';
    final String shopInitial = shopName.trim().isNotEmpty
        ? shopName.trim().substring(0, 1).toUpperCase()
        : 'T';

    return Scaffold(
      backgroundColor: surfaceCanvas,
      appBar: AppBar(
        backgroundColor: cardSurface,
        surfaceTintColor: cardSurface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: inkPrimary),
          onPressed: () {
            if (_activeSection != 0) {
              setState(() => _activeSection = 0);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          _activeSection == 0
              ? 'Toko Saya'
              : _activeSection == 1
              ? 'Produk Saya'
              : _activeSection == 2
              ? 'Status Pesanan'
              : 'Keuangan Toko',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: inkPrimary,
          ),
        ),
        actions: [
          if (_activeSection == 0)
            IconButton(
              tooltip: 'Edit Toko',
              onPressed: _enterShopEdit,
              icon: const Icon(Icons.edit_outlined, color: primaryBlue),
            ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: hairline),
        ),
      ),
      floatingActionButton: _activeSection == 1
          ? FloatingActionButton.extended(
              backgroundColor: primaryBlue,
              foregroundColor: Colors.white,
              elevation: 2,
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AddProductScreen()),
                );
                if (mounted) _loadShopData();
              },
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(
                'Tambah Produk',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            )
          : null,
      body: RefreshIndicator(
        color: primaryBlue,
        onRefresh: _loadShopData,
        child: _buildBodyBySection(
          shopName: shopName,
          shopInitial: shopInitial,
          myProducts: myProducts,
          needShipCount: needShipCount,
          cancelledCount: cancelledCount,
          shippedCount: shippedCount,
          completedCount: completedCount,
        ),
      ),
    );
  }

  Widget _buildBodyBySection({
    required String shopName,
    required String shopInitial,
    required List myProducts,
    required int needShipCount,
    required int cancelledCount,
    required int shippedCount,
    required int completedCount,
  }) {
    if (_activeSection == 1) {
      return _buildProductsSection(myProducts);
    }
    if (_activeSection == 2) {
      return _buildOrdersSection();
    }
    if (_activeSection == 3) {
      return _buildFinanceSection();
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        // 1. Kartu Profil Toko
        Container(
          color: cardSurface,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: softBlueBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primaryBlue.withValues(alpha: 0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  shopInitial,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: primaryBlue,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      (myShop['address'] ?? 'Toko aktif di BeliTine')
                          .toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => setState(() => _activeSection = 1),
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryBlue,
                  side: const BorderSide(color: primaryBlue),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Kelola Produk',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // 2. Ringkasan Saldo Selesai
        Container(
          color: cardSurface,
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ringkasan Toko',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: inkPrimary,
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _activeSection = 3),
                    child: Text(
                      'Keuangan >',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: primaryBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SALDO PESANAN SELESAI',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            AppHelper.formatRupiah(
                              _calculateAvailableBalance(),
                            ),
                            style: GoogleFonts.poppins(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () => setState(() => _activeSection = 3),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: primaryBlue,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Lihat Dana',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // 3. Status Pesanan
        Container(
          color: cardSurface,
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Status Pesanan',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: inkPrimary,
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _activeSection = 2),
                    child: Text(
                      'Riwayat Penjualan >',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _orderStatColumn(
                      count: needShipCount,
                      label: 'Perlu Dikirim',
                      highlight: needShipCount > 0,
                      onTap: () => setState(() => _activeSection = 2),
                    ),
                  ),
                  Expanded(
                    child: _orderStatColumn(
                      count: shippedCount,
                      label: 'Dikirim',
                      onTap: () => setState(() => _activeSection = 2),
                    ),
                  ),
                  Expanded(
                    child: _orderStatColumn(
                      count: completedCount,
                      label: 'Selesai',
                      onTap: () => setState(() => _activeSection = 2),
                    ),
                  ),
                  Expanded(
                    child: _orderStatColumn(
                      count: cancelledCount,
                      label: 'Pembatalan',
                      onTap: () => setState(() => _activeSection = 2),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // 4. Grid Menu Utama (Lebih Rapat / Tidak Berjarak Berlebihan)
        Container(
          color: cardSurface,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.32,
            children: [
              _menuGridItem(
                icon: Icons.inventory_2_outlined,
                label: 'Produk (${myProducts.length})',
                onTap: () => setState(() => _activeSection = 1),
              ),
              _menuGridItem(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Keuangan',
                onTap: () => setState(() => _activeSection = 3),
              ),
              _menuGridItem(
                icon: Icons.receipt_long_outlined,
                label: 'Pesanan (${incomingOrders.length})',
                onTap: () => setState(() => _activeSection = 2),
              ),
              _menuGridItem(
                icon: Icons.add_box_outlined,
                label: 'Tambah Produk',
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AddProductScreen()),
                  );
                  if (mounted) _loadShopData();
                },
              ),
              _menuGridItem(
                icon: Icons.storefront_outlined,
                label: 'Profil Toko',
                onTap: _showShopProfileSheet,
              ),
              _menuGridItem(
                icon: Icons.sync_rounded,
                label: 'Muat Ulang',
                onTap: _loadShopData,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _orderStatColumn({
    required int count,
    required String label,
    bool highlight = false,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          children: [
            Text(
              '$count',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: highlight ? primaryBlue : inkPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuGridItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: softBlueBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: primaryBlue, size: 20),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductsSection(List myProducts) {
    if (myProducts.isEmpty) {
      return _emptyState(
        icon: Icons.inventory_2_outlined,
        title: 'Belum ada produk di etalase',
        subtitle: 'Ketuk Tambah Produk untuk mulai mengunggah barang.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: myProducts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final p = myProducts[index];
        final int stock = int.tryParse('${p['stock'] ?? 0}') ?? 0;

        return AppAnimatedItem(
          index: index,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cardSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: hairline),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    ApiService.imageUrl(p['image']),
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 64,
                      height: 64,
                      color: softBlueBg,
                      child: const Icon(
                        Icons.image_outlined,
                        color: primaryBlue,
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
                        p['name']?.toString() ?? '-',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppHelper.formatRupiah(p['price']),
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        stock > 0 ? 'Stok: $stock' : 'Stok habis',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: stock > 0 ? inkSecondary : dangerRed,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => p is Map ? _openEditProductDialog(p) : null,
                  tooltip: 'Edit',
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: inkSecondary,
                    size: 20,
                  ),
                ),
                IconButton(
                  onPressed: () async {
                    await ApiService.deleteProduct(p['id']);
                    if (mounted) _loadShopData();
                  },
                  tooltip: 'Hapus',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: dangerRed,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrdersSection() {
    const filters = {
      'active': 'Perlu Diproses',
      'shipped': 'Dikirim',
      'completed': 'Selesai',
      'cancelled': 'Dibatalkan',
      'all': 'Semua',
    };
    final visibleOrders = _filteredIncomingOrders();

    return Column(
      children: [
        SizedBox(
          height: 50,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final entry in filters.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.value),
                    selected: _selectedOrderFilter == entry.key,
                    onSelected: (_) =>
                        setState(() => _selectedOrderFilter = entry.key),
                    labelStyle: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _selectedOrderFilter == entry.key
                          ? Colors.white
                          : inkSecondary,
                    ),
                    selectedColor: primaryBlue,
                    backgroundColor: cardSurface,
                    side: BorderSide(
                      color: _selectedOrderFilter == entry.key
                          ? Colors.transparent
                          : hairline,
                    ),
                    showCheckmark: false,
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _orderDateRange == null
                      ? 'Semua tanggal'
                      : '${_orderDateLabel(_orderDateRange!.start)} – ${_orderDateLabel(_orderDateRange!.end)}',
                  style: GoogleFonts.poppins(fontSize: 11, color: inkSecondary),
                ),
              ),
              TextButton.icon(
                onPressed: _selectOrderDateRange,
                icon: const Icon(Icons.date_range_rounded, size: 17),
                label: Text(
                  'Filter tanggal',
                  style: GoogleFonts.poppins(fontSize: 11),
                ),
              ),
              if (_orderDateRange != null)
                IconButton(
                  tooltip: 'Hapus filter tanggal',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _orderDateRange = null),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            itemCount: visibleOrders.isEmpty ? 1 : visibleOrders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              if (visibleOrders.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 72),
                  child: Center(
                    child: Text(
                      incomingOrders.isEmpty
                          ? 'Belum ada pesanan masuk'
                          : 'Tidak ada pesanan pada filter ini',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: inkSecondary,
                      ),
                    ),
                  ),
                );
              }

              final ord = visibleOrders[index] as Map;
              final status = (ord['order_status'] ?? 'pending')
                  .toString()
                  .toLowerCase();
              final paymentMethod = (ord['payment_method'] ?? '')
                  .toString()
                  .toUpperCase();
              final paymentStatus = (ord['payment_status'] ?? '')
                  .toString()
                  .toLowerCase();
              final canProcess =
                  (status == 'pending' || status == 'paid') &&
                  !(paymentMethod == 'MIDTRANS' && paymentStatus != 'paid');
              final canShip = status == 'packed';
              final nextStatus = canProcess
                  ? 'packed'
                  : canShip
                  ? 'shipped'
                  : null;
              final orderId = int.tryParse('${ord['id'] ?? ''}') ?? 0;
              final isUpdating = _updatingOrderIds.contains(orderId);

              return AppAnimatedItem(
                index: index,
                child: InkWell(
                  onTap: () => _openOrderDetails(ord),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                ord['invoice_code']?.toString() ?? '-',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: inkPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: softBlueBg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _sellerOrderStatusLabel(ord),
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: primaryBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pembeli: ${ord['buyer']?['name'] ?? '-'}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: inkPrimary,
                          ),
                        ),
                        if ((ord['recipient_name']?.toString() ?? '')
                                .isNotEmpty ||
                            (ord['recipient_phone']?.toString() ?? '')
                                .isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Penerima: ${ord['recipient_name'] ?? '-'} • ${ord['recipient_phone'] ?? '-'}',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: inkSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          'Alamat: ${ord['shipping_address'] ?? '-'}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pengiriman: ${ord['shipping_method'] ?? '-'} • Resi: ${ord['tracking_number'] ?? '-'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: inkSecondary,
                          ),
                        ),
                        const Divider(height: 16, color: hairline),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                AppHelper.formatRupiah(ord['total_price']),
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: inkPrimary,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _openOrderDetails(ord),
                              child: Text(
                                'Lihat Detail',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (nextStatus != null)
                              ElevatedButton(
                                onPressed: isUpdating || orderId <= 0
                                    ? null
                                    : () => _updateStatus(orderId, nextStatus),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryBlue,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: isUpdating
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        nextStatus == 'packed'
                                            ? 'Kemas'
                                            : 'Tandai Dikirim',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                          ],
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

  Widget _buildFinanceSection() {
    final completed = _calculateCompletedRevenue();
    final ongoing = _calculateOngoingRevenue();
    final available = _calculateAvailableBalance();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saldo Selesai Dapat Ditarik',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: inkSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.formatRupiah(available),
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: primaryBlue,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _openWithdrawDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Tarik Dana',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: hairline),
          ),
          child: Column(
            children: [
              _financeRow(
                'Pendapatan Bersih Pesanan Selesai',
                AppHelper.formatRupiah(completed),
              ),
              const Divider(height: 18, color: hairline),
              _financeRow(
                'Estimasi Pendapatan Bersih (Belum Selesai)',
                AppHelper.formatRupiah(ongoing),
              ),
              const Divider(height: 18, color: hairline),
              _financeRow(
                'Sudah Ditarik',
                AppHelper.formatRupiah(_withdrawnAmount),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _financeRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: inkSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: inkPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildModernInput({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String hint,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: GoogleFonts.poppins(
        color: inkPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 13.5,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(
          color: inkSecondary,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
        hintText: hint,
        hintStyle: GoogleFonts.poppins(
          color: const Color(0xFF94A3B8),
          fontSize: 12.5,
        ),
        prefixIcon: Icon(icon, color: primaryBlue, size: 20),
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryBlue, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildModernDropdown({
    required String hint,
    required IconData icon,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required void Function(String?)? onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      hint: Text(
        hint,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.poppins(color: inkSecondary, fontSize: 13),
      ),
      style: GoogleFonts.poppins(
        color: inkPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 13.5,
      ),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: primaryBlue, size: 20),
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryBlue, width: 1.5),
        ),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: inkSecondary),
            const SizedBox(height: 10),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: inkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12.5, color: inkSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// HALAMAN TAMBAH PRODUK
// ==========================================
class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _stockCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  List categories = [];
  int? selectedCategoryId;
  XFile? pickedImage;
  Uint8List? pickedImageBytes;
  bool isSaving = false;

  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color softBlueBg = Color(0xFFEFF6FF);
  static const Color surfaceCanvas = AppColors.pageBackground;
  static const Color cardSurface = Colors.white;
  static const Color fieldFill = Color(0xFFF3F4F6);
  static const Color hairline = Color(0xFFE5E7EB);
  static const Color inkPrimary = Color(0xFF111827);
  static const Color inkSecondary = Color(0xFF6B7280);

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final cats = await ApiService.getCategories();
    if (mounted && cats.isNotEmpty) {
      setState(() {
        categories = cats;
        selectedCategoryId = cats[0]['id'];
      });
    }
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      if (mounted) {
        setState(() {
          pickedImage = picked;
          pickedImageBytes = bytes;
        });
      }
    }
  }

  Future<void> _saveProduct() async {
    if (pickedImage == null ||
        _nameCtrl.text.trim().isEmpty ||
        _priceCtrl.text.trim().isEmpty ||
        _stockCtrl.text.trim().isEmpty ||
        selectedCategoryId == null) {
      AppHelper.showSnack(
        context,
        'Lengkapi semua data dan foto produk!',
        isError: true,
      );
      return;
    }

    setState(() => isSaving = true);
    try {
      final res = await ApiService.addProduct(
        categoryId: selectedCategoryId!,
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        price: _priceCtrl.text.trim(),
        stock: _stockCtrl.text.trim(),
        imageFile: pickedImage!,
      );

      if (!mounted) return;
      if (res is Map && res['status'] == true) {
        AppHelper.showSnack(context, 'Produk berhasil ditambahkan!');
        Navigator.pop(context);
      } else {
        AppHelper.showSnack(
          context,
          res is Map
              ? (res['message']?.toString() ?? 'Gagal upload produk')
              : 'Gagal upload produk',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceCanvas,
      appBar: AppBar(
        backgroundColor: cardSurface,
        surfaceTintColor: cardSurface,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: inkPrimary),
        title: Text(
          'Tambah Produk',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: inkPrimary,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: hairline),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 190,
                decoration: BoxDecoration(
                  color: cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: hairline),
                ),
                child: pickedImageBytes != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Image.memory(
                          pickedImageBytes!,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: softBlueBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 24,
                              color: primaryBlue,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Pilih foto produk',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: inkPrimary,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: hairline),
              ),
              child: Column(
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: selectedCategoryId,
                    isExpanded: true,
                    style: GoogleFonts.poppins(
                      color: inkPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    decoration: _inputDecoration(
                      'Kategori',
                      Icons.grid_view_outlined,
                    ),
                    items: categories.map<DropdownMenuItem<int>>((c) {
                      return DropdownMenuItem<int>(
                        value: c['id'],
                        child: Text(c['name']?.toString() ?? '-'),
                      );
                    }).toList(),
                    onChanged: (val) =>
                        setState(() => selectedCategoryId = val),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameCtrl,
                    style: GoogleFonts.poppins(
                      color: inkPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    decoration: _inputDecoration(
                      'Nama Produk',
                      Icons.shopping_bag_outlined,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _priceCtrl,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(
                            color: inkPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                          decoration: _inputDecoration(
                            'Harga (Rp)',
                            Icons.payments_outlined,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _stockCtrl,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(
                            color: inkPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                          decoration: _inputDecoration(
                            'Stok',
                            Icons.inventory_2_outlined,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _descCtrl,
                    maxLines: 3,
                    style: GoogleFonts.poppins(
                      color: inkPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    decoration: _inputDecoration(
                      'Deskripsi',
                      Icons.description_outlined,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: isSaving ? null : _saveProduct,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Text(
                        'Simpan Produk',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.poppins(
        color: inkSecondary,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Icon(icon, color: primaryBlue, size: 20),
      filled: true,
      fillColor: fieldFill,
      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryBlue, width: 1.5),
      ),
    );
  }
}
