import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class MapLocation {
  final double latitude;
  final double longitude;
  final String address;
  final String? detailAddress;
  final bool isApproximate;
  final String? province;
  final String? city;
  final String? district;
  final String? village;
  final String? postalCode;

  const MapLocation({
    required this.latitude,
    required this.longitude,
    required this.address,
    this.detailAddress,
    this.isApproximate = false,
    this.province,
    this.city,
    this.district,
    this.village,
    this.postalCode,
  });
}

class MapLocationLookup {
  static const _userAgent = 'BeliTine/1.0 (Indonesia location picker)';
  static DateTime? _lastRequestAt;
  static Future<void> _requestQueue = Future<void>.value();

  static Future<http.Response> _request(Uri uri) async {
    final previous = _requestQueue;
    final release = Completer<void>();
    _requestQueue = release.future;
    await previous;
    try {
      final lastRequestAt = _lastRequestAt;
      if (lastRequestAt != null) {
        final wait = lastRequestAt
            .add(const Duration(seconds: 1))
            .difference(DateTime.now());
        if (wait > Duration.zero) await Future<void>.delayed(wait);
      }
      _lastRequestAt = DateTime.now();
      return await http
          .get(
            uri,
            headers: kIsWeb ? const {} : const {'User-Agent': _userAgent},
          )
          .timeout(const Duration(seconds: 20));
    } finally {
      release.complete();
    }
  }

  static Future<MapLocation> reverse(double latitude, double longitude) async {
    final response = await _request(
      Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'format': 'jsonv2',
        'addressdetails': '1',
        'accept-language': 'id',
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Alamat peta gagal dimuat (${response.statusCode})');
    }

    final result = jsonDecode(response.body);
    if (result is! Map) {
      throw const FormatException('Data alamat peta tidak valid');
    }
    return _fromResult(result, latitude: latitude, longitude: longitude);
  }

  static Future<MapLocation> search(
    String query, {
    List<String> fallbackQueries = const [],
    bool Function()? shouldContinue,
  }) async {
    final candidates = <String>[];
    for (final candidate in [query, ...fallbackQueries]) {
      final normalized = candidate.trim();
      if (normalized.isNotEmpty && !candidates.contains(normalized)) {
        candidates.add(normalized);
      }
    }

    for (var index = 0; index < candidates.length; index++) {
      if (shouldContinue != null && !shouldContinue()) break;
      final response = await _request(
        Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': candidates[index],
          'format': 'jsonv2',
          'addressdetails': '1',
          'countrycodes': 'id',
          'accept-language': 'id',
          'limit': '1',
        }),
      );
      if (response.statusCode != 200) {
        throw Exception('Pencarian alamat gagal (${response.statusCode})');
      }

      final results = jsonDecode(response.body);
      if (results is! List || results.isEmpty || results.first is! Map) {
        continue;
      }
      final result = results.first as Map;
      final latitude = double.tryParse(result['lat']?.toString() ?? '');
      final longitude = double.tryParse(result['lon']?.toString() ?? '');
      if (latitude == null || longitude == null) {
        throw const FormatException('Koordinat hasil pencarian tidak valid');
      }
      return _fromResult(
        result,
        latitude: latitude,
        longitude: longitude,
        isApproximate: index > 0,
      );
    }
    throw Exception('Alamat belum ditemukan di peta');
  }

  static MapLocation _fromResult(
    Map result, {
    required double latitude,
    required double longitude,
    bool isApproximate = false,
  }) {
    final address = result['address'];
    final fields = address is Map ? address : const <String, dynamic>{};
    String? value(List<String> keys) {
      for (final key in keys) {
        final candidate = fields[key]?.toString().trim();
        if (candidate != null && candidate.isNotEmpty) return candidate;
      }
      return null;
    }

    final displayAddress = result['display_name']?.toString().trim();
    final detailParts = [
      value(['house_number']),
      value(['road', 'pedestrian', 'residential']),
      value(['building']),
      value(['neighbourhood', 'quarter']),
    ].whereType<String>().toSet();
    return MapLocation(
      latitude: latitude,
      longitude: longitude,
      address: displayAddress == null || displayAddress.isEmpty
          ? 'Lokasi ${latitude.toStringAsFixed(6)}, '
                '${longitude.toStringAsFixed(6)}'
          : displayAddress,
      detailAddress: detailParts.isEmpty ? null : detailParts.join(', '),
      isApproximate: isApproximate,
      province: value(['state', 'province']),
      city: value([
        'county',
        'region',
        'state_district',
        'city',
        'municipality',
        'town',
      ]),
      district: value([
        'city_district',
        'district',
        'borough',
        'suburb',
        'municipality',
        'town',
      ]),
      village: value(['village', 'hamlet', 'neighbourhood', 'suburb']),
      postalCode: value(['postcode']),
    );
  }
}

class InlineMapPicker extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final ValueChanged<MapLocation> onLocationSelected;
  final ValueChanged<MapLocation>? onAddressSearched;
  final VoidCallback? onPointChanged;
  final double height;

  const InlineMapPicker({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    required this.onLocationSelected,
    this.onAddressSearched,
    this.onPointChanged,
    this.height = 260,
  });

  @override
  State<InlineMapPicker> createState() => InlineMapPickerState();
}

class InlineMapPickerState extends State<InlineMapPicker> {
  static const Color primaryBlue = Color(0xFF2563EB);
  final MapController _mapController = MapController();
  late LatLng _selectedPoint;
  bool _isLocating = false;
  bool _isResolving = false;
  bool _mapReady = false;
  bool _isApproximate = false;
  String? _error;
  int _searchRequest = 0;

  void cancelAddressSearch() {
    _searchRequest++;
  }

  Future<MapLocation> resolveCurrentPoint() {
    return MapLocationLookup.reverse(
      _selectedPoint.latitude,
      _selectedPoint.longitude,
    );
  }

  @override
  void initState() {
    super.initState();
    _selectedPoint = LatLng(
      widget.initialLatitude ?? -2.5,
      widget.initialLongitude ?? 118,
    );
  }

  Future<void> searchAddress(
    String address, {
    List<String> fallbackQueries = const [],
  }) async {
    final query = address.trim();
    if (query.length < 6) return;
    final request = ++_searchRequest;
    try {
      final location = await MapLocationLookup.search(
        query,
        fallbackQueries: fallbackQueries,
        shouldContinue: () => mounted && request == _searchRequest,
      );
      if (!mounted || request != _searchRequest) return;
      final point = LatLng(location.latitude, location.longitude);
      setState(() {
        _selectedPoint = point;
        _isApproximate = location.isApproximate;
        _error = location.isApproximate
            ? 'Lokasi detail belum ditemukan. Peta diarahkan ke wilayah terdekat; geser pin ke titik yang tepat.'
            : null;
      });
      if (_mapReady) _mapController.move(point, 16);
      widget.onAddressSearched?.call(location);
    } catch (error) {
      if (!mounted || request != _searchRequest) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _isLocating = true;
      _error = null;
      _isApproximate = false;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Aktifkan layanan lokasi pada perangkat');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Izin lokasi belum diberikan');
      }

      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _selectedPoint = point);
      setState(() => _isApproximate = false);
      if (_mapReady) _mapController.move(point, 16);
      widget.onPointChanged?.call();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _useSelectedLocation() async {
    setState(() {
      _isResolving = true;
      _error = null;
    });
    try {
      final location = await resolveCurrentPoint();
      if (!mounted) return;
      setState(() => _isApproximate = false);
      widget.onLocationSelected(location);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isResolving = false);
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _selectedPoint,
                    initialZoom: widget.initialLatitude == null ? 5 : 15,
                    onMapReady: () => _mapReady = true,
                    onPositionChanged: (camera, hasGesture) {
                      if (hasGesture) {
                        setState(() {
                          _selectedPoint = camera.center;
                          _error = null;
                          _isApproximate = false;
                          _searchRequest++;
                        });
                        widget.onPointChanged?.call();
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.belitine_app',
                    ),
                  ],
                ),
                const Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 34),
                    child: Icon(
                      Icons.location_pin,
                      size: 44,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: FloatingActionButton.small(
                    heroTag: 'inline-current-location-${widget.key}',
                    onPressed: _isLocating ? null : _useCurrentLocation,
                    backgroundColor: Colors.white,
                    foregroundColor: primaryBlue,
                    child: _isLocating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                  ),
                ),
                Positioned(
                  left: 6,
                  bottom: 5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    color: Colors.white.withValues(alpha: 0.9),
                    child: const Text(
                      '© OpenStreetMap',
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Geser peta hingga pin berada tepat di lokasi',
          style: GoogleFonts.poppins(fontSize: 11, color: Colors.blueGrey),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          Text(
            _error!,
            style: TextStyle(
              color: _isApproximate ? const Color(0xFFB45309) : Colors.red,
              fontSize: 12,
            ),
          ),
        ],
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: _isResolving || _isApproximate
              ? null
              : _useSelectedLocation,
          icon: _isResolving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.location_on_outlined),
          label: Text(
            _isApproximate
                ? 'Geser pin ke titik yang tepat'
                : 'Gunakan alamat ini',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(44),
          ),
        ),
      ],
    );
  }
}

class MapPickerScreen extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialAddress;

  const MapPickerScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialAddress,
  });

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);

  final MapController _mapController = MapController();
  late LatLng _selectedPoint;
  bool _isLocating = false;
  bool _isResolvingAddress = false;
  String _resolvedAddress = '';

  @override
  void initState() {
    super.initState();
    _selectedPoint = LatLng(
      widget.initialLatitude ?? -2.5,
      widget.initialLongitude ?? 118,
    );
    _resolvedAddress = widget.initialAddress?.trim() ?? '';
    if ((widget.initialLatitude == null || widget.initialLongitude == null) &&
        _resolvedAddress.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _centerOnInitialAddress(_resolvedAddress);
      });
    }
  }

  Future<void> _centerOnInitialAddress(String address) async {
    if (!mounted) return;
    setState(() => _isResolvingAddress = true);
    try {
      final location = await MapLocationLookup.search(address);
      if (!mounted) return;
      final point = LatLng(location.latitude, location.longitude);
      _mapController.move(point, 16);
      setState(() {
        _selectedPoint = point;
        _resolvedAddress = location.address;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _resolvedAddress =
              '${error.toString().replaceFirst('Exception: ', '')}. '
              'Geser peta ke titik tujuan.';
        });
      }
    } finally {
      if (mounted) setState(() => _isResolvingAddress = false);
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Aktifkan layanan lokasi pada perangkat');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Izin lokasi belum diberikan');
      }

      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _selectedPoint = point);
      _mapController.move(point, 16);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _confirmLocation() async {
    setState(() => _isResolvingAddress = true);
    try {
      final location = await MapLocationLookup.reverse(
        _selectedPoint.latitude,
        _selectedPoint.longitude,
      );
      if (!mounted) return;
      Navigator.pop(context, location);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isResolvingAddress = false);
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(
          'Pilih Lokasi di Peta',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: textDark,
          ),
        ),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedPoint,
              initialZoom: widget.initialLatitude == null ? 5 : 15,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture) {
                  setState(() {
                    _selectedPoint = camera.center;
                    _resolvedAddress = '';
                  });
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.belitine_app',
              ),
            ],
          ),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 38),
              child: Icon(
                Icons.location_pin,
                size: 48,
                color: Color(0xFFDC2626),
              ),
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: FloatingActionButton.small(
              heroTag: 'current-location',
              onPressed: _isLocating ? null : _useCurrentLocation,
              backgroundColor: Colors.white,
              foregroundColor: primaryBlue,
              child: _isLocating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Text(
                  '© OpenStreetMap contributors',
                  style: TextStyle(fontSize: 10, color: textGrey),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 16,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _resolvedAddress.isEmpty
                          ? 'Geser peta hingga pin berada di lokasi alamat'
                          : _resolvedAddress,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_selectedPoint.latitude.toStringAsFixed(6)}, '
                      '${_selectedPoint.longitude.toStringAsFixed(6)}',
                      style: GoogleFonts.poppins(fontSize: 11, color: textGrey),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _isResolvingAddress ? null : _confirmLocation,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      child: _isResolvingAddress
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Gunakan Lokasi Ini'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
