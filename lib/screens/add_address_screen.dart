import 'dart:async';
import 'dart:convert';

import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import 'map_picker_screen.dart';

class AddAddressScreen extends StatefulWidget {
  final Map<String, dynamic>? address;

  const AddAddressScreen({super.key, this.address});

  @override
  State<AddAddressScreen> createState() => _AddAddressScreenState();
}

class _AddAddressScreenState extends State<AddAddressScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const String _regionsBaseUrl =
      'https://www.emsifa.com/api-wilayah-indonesia/api';

  final _labelCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _postalCtrl = TextEditingController();
  final _mapKey = GlobalKey<InlineMapPickerState>();

  List<Map<String, dynamic>> _provinces = [];
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _districts = [];
  List<Map<String, dynamic>> _villages = [];

  String? _provinceId;
  String? _cityId;
  String? _districtId;
  String? _villageId;
  String? _provinceName;
  String? _cityName;
  String? _districtName;
  String? _villageName;

  bool _isLoadingProvinces = true;
  bool _isLoadingCities = false;
  bool _isLoadingDistricts = false;
  bool _isLoadingVillages = false;
  bool _isSaving = false;
  bool _isDefault = false;
  String? _regionError;
  String? _postalCodeError;
  Timer? _mapSearchTimer;
  int _mapRegionRequest = 0;
  bool _isApplyingMapLocation = false;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    final address = widget.address;
    if (address != null) {
      _labelCtrl.text = address['label']?.toString() ?? '';
      _recipientCtrl.text = address['recipient_name']?.toString() ?? '';
      _phoneCtrl.text = address['phone']?.toString() ?? '';
      _addressCtrl.text = address['address']?.toString() ?? '';
      _postalCtrl.text = address['postal_code']?.toString() ?? '';
      _latitude = double.tryParse(address['latitude']?.toString() ?? '');
      _longitude = double.tryParse(address['longitude']?.toString() ?? '');
      _isDefault =
          address['is_default'] == true ||
          address['is_default']?.toString() == '1';
    }
    _addressCtrl.addListener(_scheduleMapSync);
    _loadProvinces();
  }

  @override
  void dispose() {
    _mapSearchTimer?.cancel();
    _addressCtrl.removeListener(_scheduleMapSync);
    _labelCtrl.dispose();
    _recipientCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _postalCtrl.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _getRegions(String url) async {
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Gagal memuat pilihan wilayah (${response.statusCode})');
    }
    final data = jsonDecode(response.body);
    if (data is! List) {
      throw const FormatException('Format data wilayah tidak valid');
    }
    return data
        .whereType<Map>()
        .map(
          (region) =>
              region.map((key, value) => MapEntry(key.toString(), value)),
        )
        .toList();
  }

  Map<String, dynamic>? _findRegion(
    List<Map<String, dynamic>> regions,
    String? name,
  ) {
    if (name == null || name.trim().isEmpty) return null;
    final normalizedName = _normalizeRegionName(name);
    for (final region in regions) {
      if (_normalizeRegionName(region['name']?.toString() ?? '') ==
          normalizedName) {
        return region;
      }
    }
    return null;
  }

  String _normalizeRegionName(String name) {
    return name
        .toLowerCase()
        .replaceFirst(RegExp(r'^(kabupaten|kota|kecamatan)\s+'), '')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  void _scheduleMapSync() {
    if (_isApplyingMapLocation) return;
    _mapSearchTimer?.cancel();
    _mapKey.currentState?.cancelAddressSearch();
    if (_latitude != null || _longitude != null) {
      setState(() {
        _latitude = null;
        _longitude = null;
      });
    }
    final query = [
      _addressCtrl.text.trim(),
      _villageName,
      _districtName,
      _cityName,
      _provinceName,
      'Indonesia',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    if (query.length < 10) return;
    final regionQuery = [
      _villageName,
      _districtName,
      _cityName,
      _provinceName,
      'Indonesia',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    final districtQuery = [
      _districtName,
      _cityName,
      _provinceName,
      'Indonesia',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    final cityQuery = [
      _cityName,
      _provinceName,
      'Indonesia',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
    _mapSearchTimer = Timer(const Duration(milliseconds: 1200), () {
      _mapKey.currentState?.searchAddress(
        query,
        fallbackQueries: [
          regionQuery,
          districtQuery,
          cityQuery,
        ].where((candidate) => candidate.toLowerCase() != 'indonesia').toList(),
      );
    });
  }

  void _onMapAddressSearched(MapLocation location) {
    if (location.isApproximate) {
      setState(() {
        _latitude = null;
        _longitude = null;
      });
      return;
    }
    final selectedVillage = _villageName;
    if (selectedVillage == null) return;
    final matchesVillage =
        _normalizeRegionName(location.village ?? '') ==
            _normalizeRegionName(selectedVillage) ||
        location.address.toLowerCase().contains(selectedVillage.toLowerCase());
    if (!matchesVillage) return;

    setState(() {
      _latitude = location.latitude;
      _longitude = location.longitude;
      if (location.postalCode != null) {
        _postalCtrl.text = location.postalCode!;
        _postalCodeError = null;
      } else {
        _postalCodeError =
            'Kode pos otomatis tidak tersedia untuk wilayah ini.';
      }
    });
  }

  Future<void> _applyMapLocation(MapLocation location) async {
    _isApplyingMapLocation = true;
    setState(() {
      _latitude = location.latitude;
      _longitude = location.longitude;
      _addressCtrl.text = location.detailAddress ?? location.address;
      if (location.postalCode != null) {
        _postalCtrl.text = location.postalCode!;
        _postalCodeError = null;
      } else {
        _postalCtrl.clear();
        _postalCodeError = null;
      }
    });
    _isApplyingMapLocation = false;

    final request = ++_mapRegionRequest;
    if (_provinces.isEmpty) await _loadProvinces();
    if (!mounted || request != _mapRegionRequest) return;

    try {
      final province = _findRegion(_provinces, location.province);
      final provinceId = province?['id']?.toString();
      if (province == null || provinceId == null) {
        AppHelper.showSnack(
          context,
          'Wilayah dari peta belum cocok dengan daftar. Pilih wilayah pada formulir.',
          isError: true,
        );
        return;
      }

      setState(() {
        _provinceId = provinceId;
        _provinceName = province['name']?.toString();
        _cities = [];
        _districts = [];
        _villages = [];
        _cityId = null;
        _districtId = null;
        _villageId = null;
        _cityName = null;
        _districtName = null;
        _villageName = null;
      });

      final cities = await _getRegions(
        '$_regionsBaseUrl/regencies/$provinceId.json',
      );
      if (!mounted || request != _mapRegionRequest) return;
      final city = _findRegion(cities, location.city);
      final cityId = city?['id']?.toString();
      setState(() => _cities = cities);
      if (city == null || cityId == null) {
        AppHelper.showSnack(
          context,
          'Kabupaten/kota dari titik peta tidak ditemukan. Silakan pilih manual.',
          isError: true,
        );
        return;
      }

      setState(() {
        _cityId = cityId;
        _cityName = city['name']?.toString();
      });
      final districts = await _getRegions(
        '$_regionsBaseUrl/districts/$cityId.json',
      );
      if (!mounted || request != _mapRegionRequest) return;
      final district = _findRegion(districts, location.district);
      final districtId = district?['id']?.toString();
      setState(() => _districts = districts);
      if (district == null || districtId == null) {
        AppHelper.showSnack(
          context,
          'Kecamatan dari titik peta tidak ditemukan. Silakan pilih manual.',
          isError: true,
        );
        return;
      }

      setState(() {
        _districtId = districtId;
        _districtName = district['name']?.toString();
      });
      final villages = await _getRegions(
        '$_regionsBaseUrl/villages/$districtId.json',
      );
      if (!mounted || request != _mapRegionRequest) return;
      final village = _findRegion(villages, location.village);
      final villageId = village?['id']?.toString();
      setState(() {
        _villages = villages;
        if (village != null && villageId != null) {
          _villageId = villageId;
          _villageName = village['name']?.toString();
        }
      });
      if (location.postalCode == null && villageId != null) {
        setState(
          () => _postalCodeError =
              'Kode pos otomatis tidak tersedia untuk wilayah ini.',
        );
      }
    } catch (error) {
      if (mounted && request == _mapRegionRequest) {
        AppHelper.showSnack(
          context,
          error.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  Future<void> _loadProvinces() async {
    setState(() {
      _isLoadingProvinces = true;
      _regionError = null;
    });
    try {
      final provinces = await _getRegions('$_regionsBaseUrl/provinces.json');
      if (!mounted) return;
      setState(() {
        _provinces = provinces;
        _isLoadingProvinces = false;
      });

      final savedProvince = widget.address?['province']?.toString();
      final match = _findRegion(provinces, savedProvince);
      if (match != null) {
        final id = match['id']?.toString();
        if (id != null) {
          setState(() {
            _provinceId = id;
            _provinceName = match['name']?.toString();
          });
          await _loadCities(id, restoreAddress: true);
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingProvinces = false;
        _regionError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadCities(
    String provinceId, {
    bool restoreAddress = false,
  }) async {
    setState(() {
      _isLoadingCities = true;
      _regionError = null;
      if (!restoreAddress) {
        _cities = [];
        _districts = [];
        _villages = [];
        _cityId = null;
        _districtId = null;
        _villageId = null;
        _cityName = null;
        _districtName = null;
        _villageName = null;
        _postalCtrl.clear();
        _postalCodeError = null;
      }
    });
    try {
      final cities = await _getRegions(
        '$_regionsBaseUrl/regencies/$provinceId.json',
      );
      if (!mounted || _provinceId != provinceId) return;
      setState(() {
        _cities = cities;
        _isLoadingCities = false;
      });

      if (restoreAddress) {
        final match = _findRegion(cities, widget.address?['city']?.toString());
        final id = match?['id']?.toString();
        if (match != null && id != null) {
          setState(() {
            _cityId = id;
            _cityName = match['name']?.toString();
          });
          await _loadDistricts(id, restoreAddress: true);
        }
      }
    } catch (error) {
      if (!mounted || _provinceId != provinceId) return;
      setState(() {
        _isLoadingCities = false;
        _regionError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadDistricts(
    String cityId, {
    bool restoreAddress = false,
  }) async {
    setState(() {
      _isLoadingDistricts = true;
      _regionError = null;
      if (!restoreAddress) {
        _districts = [];
        _villages = [];
        _districtId = null;
        _villageId = null;
        _districtName = null;
        _villageName = null;
        _postalCtrl.clear();
        _postalCodeError = null;
      }
    });
    try {
      final districts = await _getRegions(
        '$_regionsBaseUrl/districts/$cityId.json',
      );
      if (!mounted || _cityId != cityId) return;
      setState(() {
        _districts = districts;
        _isLoadingDistricts = false;
      });

      if (restoreAddress) {
        final match = _findRegion(
          districts,
          widget.address?['district']?.toString(),
        );
        final id = match?['id']?.toString();
        if (match != null && id != null) {
          setState(() {
            _districtId = id;
            _districtName = match['name']?.toString();
          });
          await _loadVillages(id, restoreAddress: true);
        }
      }
    } catch (error) {
      if (!mounted || _cityId != cityId) return;
      setState(() {
        _isLoadingDistricts = false;
        _regionError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadVillages(
    String districtId, {
    bool restoreAddress = false,
  }) async {
    setState(() {
      _isLoadingVillages = true;
      _regionError = null;
      if (!restoreAddress) {
        _villages = [];
        _villageId = null;
        _villageName = null;
        _postalCtrl.clear();
        _postalCodeError = null;
      }
    });
    try {
      final villages = await _getRegions(
        '$_regionsBaseUrl/villages/$districtId.json',
      );
      if (!mounted || _districtId != districtId) return;
      setState(() {
        _villages = villages;
        _isLoadingVillages = false;
      });

      if (restoreAddress) {
        final match = _findRegion(
          villages,
          widget.address?['village']?.toString(),
        );
        final id = match?['id']?.toString();
        if (match != null && id != null) {
          setState(() {
            _villageId = id;
            _villageName = match['name']?.toString();
          });
        }
      }
    } catch (error) {
      if (!mounted || _districtId != districtId) return;
      setState(() {
        _isLoadingVillages = false;
        _regionError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _saveAddress() async {
    if (_recipientCtrl.text.trim().isEmpty ||
        _phoneCtrl.text.trim().isEmpty ||
        _addressCtrl.text.trim().isEmpty ||
        _provinceId == null ||
        _cityId == null ||
        _districtId == null ||
        _villageId == null) {
      AppHelper.showSnack(
        context,
        'Lengkapi penerima, nomor telepon, alamat, dan seluruh pilihan wilayah',
        isError: true,
      );
      return;
    }

    if (_latitude == null || _longitude == null) {
      AppHelper.showSnack(
        context,
        'Pilih titik alamat melalui peta agar ongkir dapat dihitung',
        isError: true,
      );
      return;
    }

    final addressId = int.tryParse(widget.address?['id']?.toString() ?? '');
    final label = _labelCtrl.text.trim().isEmpty
        ? 'Rumah'
        : _labelCtrl.text.trim();
    final recipientName = _recipientCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final address = _addressCtrl.text.trim();
    final province = _provinceName;
    final city = _cityName;
    final district = _districtName;
    final village = _villageName;
    final postalCode = _postalCtrl.text.trim().isEmpty
        ? null
        : _postalCtrl.text.trim();

    setState(() => _isSaving = true);
    final res = addressId == null
        ? await ApiService.createAddress(
            label: label,
            recipientName: recipientName,
            phone: phone,
            address: address,
            province: province,
            city: city,
            district: district,
            village: village,
            postalCode: postalCode,
            latitude: _latitude,
            longitude: _longitude,
            isDefault: _isDefault,
          )
        : await ApiService.updateAddress(
            addressId,
            label: label,
            recipientName: recipientName,
            phone: phone,
            address: address,
            province: province,
            city: city,
            district: district,
            village: village,
            postalCode: postalCode,
            latitude: _latitude,
            longitude: _longitude,
            isDefault: _isDefault,
          );
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (res is Map && res['status'] == true) {
      AppHelper.showSnack(
        context,
        addressId == null
            ? 'Alamat berhasil disimpan'
            : 'Alamat berhasil diperbarui',
      );
      Navigator.pop(context, true);
    } else {
      AppHelper.showSnack(
        context,
        res is Map
            ? res['message']?.toString() ?? 'Gagal menyimpan alamat'
            : 'Gagal menyimpan alamat',
        isError: true,
      );
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
    );
  }

  Widget _regionDropdown({
    required String label,
    required IconData icon,
    required String? selectedId,
    required List<Map<String, dynamic>> regions,
    required bool isLoading,
    required bool isEnabled,
    required ValueChanged<String?>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: selectedId,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
        hint: Text(isLoading ? 'Memuat $label...' : 'Pilih $label'),
        items: regions
            .map(
              (region) => DropdownMenuItem<String>(
                value: region['id']?.toString(),
                child: Text(
                  region['name']?.toString() ?? '',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: isEnabled && !isLoading ? onChanged : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: Text(
          widget.address == null ? 'Tambah Alamat' : 'Edit Alamat',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih titik alamat',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                InlineMapPicker(
                  key: _mapKey,
                  initialLatitude: _latitude,
                  initialLongitude: _longitude,
                  onLocationSelected: _applyMapLocation,
                  onAddressSearched: _onMapAddressSearched,
                  onPointChanged: () {
                    if (_latitude != null || _longitude != null) {
                      setState(() {
                        _latitude = null;
                        _longitude = null;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          _field(_labelCtrl, 'Label (Rumah/Kantor)', Icons.bookmark_outline),
          _field(_recipientCtrl, 'Nama Penerima', Icons.person_outline),
          _field(
            _phoneCtrl,
            'Nomor Telepon',
            Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          _regionDropdown(
            label: 'Provinsi',
            icon: Icons.map_outlined,
            selectedId: _provinceId,
            regions: _provinces,
            isLoading: _isLoadingProvinces,
            isEnabled: true,
            onChanged: (id) {
              if (id == null) return;
              final province = _provinces.firstWhere(
                (region) => region['id']?.toString() == id,
              );
              setState(() {
                _provinceId = id;
                _provinceName = province['name']?.toString();
                _cityName = null;
                _districtName = null;
                _villageName = null;
                _postalCtrl.clear();
                _postalCodeError = null;
              });
              _loadCities(id);
              _scheduleMapSync();
            },
          ),
          _regionDropdown(
            label: 'Kabupaten/Kota',
            icon: Icons.location_city_outlined,
            selectedId: _cityId,
            regions: _cities,
            isLoading: _isLoadingCities,
            isEnabled: _provinceId != null,
            onChanged: (id) {
              if (id == null) return;
              final city = _cities.firstWhere(
                (region) => region['id']?.toString() == id,
              );
              setState(() {
                _cityId = id;
                _cityName = city['name']?.toString();
                _districtName = null;
                _villageName = null;
                _postalCtrl.clear();
                _postalCodeError = null;
              });
              _loadDistricts(id);
              _scheduleMapSync();
            },
          ),
          _regionDropdown(
            label: 'Kecamatan',
            icon: Icons.place_outlined,
            selectedId: _districtId,
            regions: _districts,
            isLoading: _isLoadingDistricts,
            isEnabled: _cityId != null,
            onChanged: (id) {
              if (id == null) return;
              final district = _districts.firstWhere(
                (region) => region['id']?.toString() == id,
              );
              setState(() {
                _districtId = id;
                _districtName = district['name']?.toString();
                _villageName = null;
                _postalCtrl.clear();
                _postalCodeError = null;
              });
              _loadVillages(id);
              _scheduleMapSync();
            },
          ),
          _regionDropdown(
            label: 'Desa/Kelurahan',
            icon: Icons.holiday_village_outlined,
            selectedId: _villageId,
            regions: _villages,
            isLoading: _isLoadingVillages,
            isEnabled: _districtId != null,
            onChanged: (id) {
              if (id == null) return;
              final village = _villages.firstWhere(
                (region) => region['id']?.toString() == id,
              );
              setState(() {
                _villageId = id;
                _villageName = village['name']?.toString();
                _postalCtrl.clear();
                _postalCodeError = null;
              });
              _postalCodeError = null;
              _scheduleMapSync();
            },
          ),
          if (_regionError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _regionError!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadProvinces,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          TextField(
            controller: _postalCtrl,
            readOnly: true,
            decoration: InputDecoration(
              labelText: 'Kode Pos (otomatis)',
              prefixIcon: const Icon(Icons.pin_outlined),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          if (_postalCodeError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 12),
              child: Text(
                _postalCodeError!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          _field(
            _addressCtrl,
            'Detail Alamat (jalan, nomor rumah, RT/RW)',
            Icons.home_outlined,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            value: _isDefault,
            onChanged: (value) => setState(() => _isDefault = value),
            title: const Text('Jadikan alamat utama'),
            activeThumbColor: primaryBlue,
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _isSaving ? null : _saveAddress,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    widget.address == null
                        ? 'Simpan Alamat'
                        : 'Simpan Perubahan',
                  ),
          ),
        ],
      ),
    );
  }
}
