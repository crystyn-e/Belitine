import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import 'add_address_screen.dart';

class AddressBookScreen extends StatefulWidget {
  final bool allowSelection;

  const AddressBookScreen({super.key, this.allowSelection = false});

  @override
  State<AddressBookScreen> createState() => _AddressBookScreenState();
}

class _AddressBookScreenState extends State<AddressBookScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);

  List<Map<String, dynamic>> _addresses = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  bool _isDefault(Map<String, dynamic> address) {
    final value = address['is_default'];
    return value == true || value == 1 || value?.toString() == '1';
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final res = await ApiService.getAddresses();
    if (!mounted) return;
    if (res is Map && res['status'] == true && res['data'] is List) {
      setState(() {
        _addresses = (res['data'] as List)
            .map(_asMap)
            .where((address) => address.isNotEmpty)
            .toList();
        _isLoading = false;
      });
    } else {
      setState(() {
        _error = res is Map
            ? res['message']?.toString() ?? 'Gagal memuat alamat'
            : 'Gagal memuat alamat';
        _isLoading = false;
      });
    }
  }

  Future<void> _addAddress() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddAddressScreen()),
    );
    if (saved == true && mounted) await _loadAddresses();
  }

  Future<void> _editAddress(Map<String, dynamic> address) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AddAddressScreen(address: address)),
    );
    if (saved == true && mounted) await _loadAddresses();
  }

  Future<void> _setDefault(Map<String, dynamic> address) async {
    final id = int.tryParse(address['id']?.toString() ?? '');
    if (id == null) return;
    final res = await ApiService.setDefaultAddress(id);
    if (!mounted) return;
    if (res is Map && res['status'] == true) {
      await _loadAddresses();
    } else {
      AppHelper.showSnack(
        context,
        res is Map
            ? res['message']?.toString() ?? 'Gagal mengubah alamat utama'
            : 'Gagal mengubah alamat utama',
        isError: true,
      );
    }
  }

  Future<void> _deleteAddress(Map<String, dynamic> address) async {
    final id = int.tryParse(address['id']?.toString() ?? '');
    if (id == null) return;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus alamat?'),
        content: Text(
          'Alamat "${address['label']?.toString() ?? 'ini'}" akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) return;
    final res = await ApiService.deleteAddress(id);
    if (!mounted) return;
    if (res is Map && res['status'] == true) {
      await _loadAddresses();
    } else {
      AppHelper.showSnack(
        context,
        res is Map
            ? res['message']?.toString() ?? 'Gagal menghapus alamat'
            : 'Gagal menghapus alamat',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: Text(
          widget.allowSelection ? 'Pilih Alamat' : 'Alamat Saya',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addAddress,
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Tambah Alamat'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _loadAddresses,
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            )
          : _addresses.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_off_outlined,
                      size: 48,
                      color: primaryBlue,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Belum ada alamat tersimpan',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tambahkan alamat dan tentukan titiknya di peta.',
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadAddresses,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                itemCount: _addresses.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final address = _addresses[index];
                  final isDefault = _isDefault(address);
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.allowSelection
                          ? () => Navigator.pop(context, address)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  color: primaryBlue,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    address['label']?.toString() ?? 'Alamat',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (isDefault)
                                  const Chip(
                                    label: Text('Utama'),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                PopupMenuButton<String>(
                                  onSelected: (action) {
                                    if (action == 'edit') {
                                      _editAddress(address);
                                    } else if (action == 'default') {
                                      _setDefault(address);
                                    } else if (action == 'delete') {
                                      _deleteAddress(address);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit alamat'),
                                    ),
                                    if (!isDefault)
                                      const PopupMenuItem(
                                        value: 'default',
                                        child: Text('Jadikan utama'),
                                      ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Hapus alamat'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${address['recipient_name'] ?? ''}  ${address['phone'] ?? ''}',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              address['address']?.toString() ?? '',
                              style: GoogleFonts.poppins(fontSize: 12),
                            ),
                            if (widget.allowSelection) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  'Gunakan alamat ini',
                                  style: GoogleFonts.poppins(
                                    color: primaryBlue,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
