import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import 'map_picker_screen.dart';

class EditOrderScreen extends StatefulWidget {
  final dynamic order;

  const EditOrderScreen({super.key, required this.order});

  @override
  State<EditOrderScreen> createState() => _EditOrderScreenState();
}

class _EditOrderScreenState extends State<EditOrderScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color pageBg = Color(0xFFF3F4F6);

  final _recipientNameCtrl = TextEditingController();
  final _recipientPhoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _isSaving = false;
  bool _isResolvingAddress = false;
  bool _isUpdatingAddressFromMap = false;
  double? _latitude;
  double? _longitude;
  String? _addressAtCoordinates;

  @override
  void initState() {
    super.initState();
    final order = _asMap(widget.order);
    final buyer = _asMap(order['buyer']);
    _recipientNameCtrl.text =
        order['recipient_name']?.toString() ?? buyer['name']?.toString() ?? '';
    _recipientPhoneCtrl.text =
        order['recipient_phone']?.toString() ??
        buyer['phone']?.toString() ??
        '';
    _addressCtrl.text = order['shipping_address']?.toString() ?? '';
    _latitude = double.tryParse(order['buyer_latitude']?.toString() ?? '');
    _longitude = double.tryParse(order['buyer_longitude']?.toString() ?? '');
    if (_latitude != null && _longitude != null) {
      _addressAtCoordinates = _addressCtrl.text.trim();
    }
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  @override
  void dispose() {
    _recipientNameCtrl.dispose();
    _recipientPhoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectLocation() async {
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
    _isUpdatingAddressFromMap = true;
    _addressCtrl.text = location.address;
    _isUpdatingAddressFromMap = false;
    setState(() {
      _latitude = location.latitude;
      _longitude = location.longitude;
      _addressAtCoordinates = location.address.trim();
    });
  }

  Future<bool> _resolveCoordinatesFromAddress() async {
    if (_latitude != null && _longitude != null) return true;

    setState(() => _isResolvingAddress = true);
    try {
      final location = await MapLocationLookup.search(_addressCtrl.text.trim());
      if (!mounted) return false;
      setState(() {
        _latitude = location.latitude;
        _longitude = location.longitude;
        _addressAtCoordinates = _addressCtrl.text.trim();
      });
      return true;
    } catch (error) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          '${error.toString().replaceFirst('Exception: ', '')}. '
          'Lengkapi alamat atau pilih titik di peta.',
          isError: true,
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isResolvingAddress = false);
    }
  }

  Future<void> _saveChanges() async {
    if (_recipientNameCtrl.text.trim().isEmpty ||
        _recipientPhoneCtrl.text.trim().isEmpty) {
      AppHelper.showSnack(
        context,
        'Nama dan nomor telepon penerima wajib diisi',
        isError: true,
      );
      return;
    }
    if (_addressCtrl.text.trim().isEmpty) {
      AppHelper.showSnack(
        context,
        'Alamat pengiriman wajib diisi',
        isError: true,
      );
      return;
    }
    if (!await _resolveCoordinatesFromAddress() || !mounted) return;

    final orderId = int.tryParse(_asMap(widget.order)['id']?.toString() ?? '');
    if (orderId == null) {
      AppHelper.showSnack(context, 'ID pesanan tidak valid', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    final res = await ApiService.editOrder(
      orderId,
      recipientName: _recipientNameCtrl.text.trim(),
      recipientPhone: _recipientPhoneCtrl.text.trim(),
      shippingAddress: _addressCtrl.text.trim(),
      buyerLatitude: _latitude,
      buyerLongitude: _longitude,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (res is Map && res['status'] == true) {
      AppHelper.showSnack(context, 'Alamat pesanan berhasil diperbarui');
      Navigator.pop(context, true);
    } else {
      AppHelper.showSnack(
        context,
        res is Map
            ? res['message']?.toString() ?? 'Gagal memperbarui pesanan'
            : 'Gagal memperbarui pesanan',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        title: Text(
          'Edit Alamat Pesanan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tujuan Pengiriman',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _recipientNameCtrl,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 255,
                    decoration: const InputDecoration(
                      labelText: 'Nama Penerima',
                      counterText: '',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _recipientPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 30,
                    decoration: const InputDecoration(
                      labelText: 'Nomor Telepon Penerima',
                      counterText: '',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _addressCtrl,
                    maxLines: 3,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Lengkap (jalan, wilayah, kode pos)',
                      counterText: '',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      if (_isUpdatingAddressFromMap ||
                          value.trim() == _addressAtCoordinates ||
                          (_latitude == null && _longitude == null)) {
                        return;
                      }
                      setState(() {
                        _latitude = null;
                        _longitude = null;
                      });
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Titik peta opsional. Jika tidak dipilih, lokasi dicari otomatis dari alamat.',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _isResolvingAddress ? null : _selectLocation,
                    icon: const Icon(Icons.map_outlined),
                    label: Text(
                      _latitude == null
                          ? 'Pilih titik di peta (opsional)'
                          : 'Ubah titik peta',
                    ),
                  ),
                  if (_isResolvingAddress) const LinearProgressIndicator(),
                  if (_latitude != null && _longitude != null)
                    Text(
                      'Koordinat: ${_latitude!.toStringAsFixed(6)}, '
                      '${_longitude!.toStringAsFixed(6)}',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
            onPressed: _isSaving || _isResolvingAddress ? null : _saveChanges,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            child: _isSaving || _isResolvingAddress
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text('Simpan Perubahan'),
          ),
        ),
      ),
    );
  }
}
