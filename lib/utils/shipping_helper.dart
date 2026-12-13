import 'dart:math' as math;

class ShopShippingBreakdown {
  final int shopId;
  final String shopName;
  final String originLabel;
  final double distanceKm;
  final double shippingCost;
  final double subtotal;

  const ShopShippingBreakdown({
    required this.shopId,
    required this.shopName,
    required this.originLabel,
    required this.distanceKm,
    required this.shippingCost,
    required this.subtotal,
  });

  Map<String, dynamic> toJson() => {
    'shop_id': shopId,
    'shop_name': shopName,
    'origin_label': originLabel,
    'distance_km': distanceKm,
    'shipping_cost': shippingCost,
    'subtotal': subtotal,
  };
}

class ShippingCalculator {
  static const double baseFare = 8000;
  static const double perKmFare = 2500;
  static const double minShipping = 8000;

  static const Map<String, List<double>> _cityFallbackCoords = {
    'pekanbaru': [0.5071, 101.4478],
    'dumai': [1.6667, 101.4500],
    'jakarta': [-6.2088, 106.8456],
    'jakarta pusat': [-6.1862, 106.8341],
    'jakarta selatan': [-6.2615, 106.8106],
    'jakarta barat': [-6.1683, 106.7588],
    'jakarta timur': [-6.2250, 106.9004],
    'jakarta utara': [-6.1214, 106.9000],
    'bekasi': [-6.2383, 106.9756],
    'depok': [-6.4025, 106.7942],
    'tangerang': [-6.1783, 106.6319],
    'bogor': [-6.5971, 106.8060],
    'bandung': [-6.9175, 107.6191],
    'semarang': [-6.9667, 110.4167],
    'yogyakarta': [-7.7956, 110.3695],
    'surabaya': [-7.2575, 112.7521],
    'malang': [-7.9666, 112.6326],
    'medan': [3.5952, 98.6722],
    'padang': [-0.9471, 100.4172],
    'palembang': [-2.9761, 104.7754],
    'makassar': [-5.1477, 119.4327],
    'denpasar': [-8.6705, 115.2126],
    'balikpapan': [-1.2379, 116.8529],
    'banjarmasin': [-3.3186, 114.5944],
    'pontianak': [-0.0263, 109.3425],
  };

  static double? parseCoord(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) {
      final d = raw.toDouble();
      return d == 0.0 ? null : d;
    }
    final s = raw.toString().trim().replaceAll(',', '.');
    if (s.isEmpty) return null;
    final parsed = double.tryParse(s);
    if (parsed == null || parsed == 0.0) return null;
    return parsed;
  }

  static List<double>? resolveCoords({
    dynamic lat,
    dynamic lng,
    String? textHint,
  }) {
    final parsedLat = parseCoord(lat);
    final parsedLng = parseCoord(lng);
    if (parsedLat != null && parsedLng != null) {
      return [parsedLat, parsedLng];
    }

    final hint = (textHint ?? '').toLowerCase();
    if (hint.isNotEmpty) {
      for (final entry in _cityFallbackCoords.entries) {
        if (hint.contains(entry.key)) {
          return entry.value;
        }
      }
    }
    return null;
  }

  static double distanceInKm({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    final rawKm = earthRadiusKm * c;
    final roadEstimateKm = rawKm * 1.25;
    return double.parse(roadEstimateKm.toStringAsFixed(2));
  }

  // Tanpa gratis ongkir otomatis sebelum checkout
  static double calculateCostByDistanceKm(double distanceKm) {
    final safeKm = distanceKm < 0 ? 0.0 : distanceKm;
    final estimated = baseFare + (safeKm * perKmFare);
    final roundedTo500 = (estimated / 500).round() * 500.0;
    return roundedTo500 < minShipping ? minShipping : roundedTo500;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
