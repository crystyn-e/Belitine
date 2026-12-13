import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _userNameKey = 'auth_user_name';
  static const Duration _requestTimeout = Duration(seconds: 20);

  // ==========================================
  // LOGIKA OTOMATIS URL (Web vs Emulator)
  // ==========================================
  static String get hostUrl {
    if (kIsWeb) {
      // Jika jalan di Chrome / Web
      return 'http://127.0.0.1:8000';
    } else if (Platform.isAndroid) {
      // Jika jalan di Emulator Android Studio
      return 'http://10.0.2.2:8000';
    } else {
      // iOS Simulator atau platform lainnya
      return 'http://127.0.0.1:8000';
    }
  }

  static String get baseUrl => '$hostUrl/api';

  static String imageUrl(String? path) {
    if (path == null || path.trim().isEmpty) {
      return 'https://via.placeholder.com/300x300.png?text=BeliTine';
    }
    final cleanPath = path.trim();
    if (cleanPath.startsWith('http://') || cleanPath.startsWith('https://')) {
      return cleanPath;
    }
    // GUNAKAN PROXY LARAVEL UNTUK MENGATASI CORS
    return '$baseUrl/image-proxy?path=${Uri.encodeComponent(cleanPath)}';
  }

  // Mengambil gambar sebagai bytes (untuk Flutter Web)
  static Future<Uint8List?> getImageBytes(String? path) async {
    if (path == null || path.trim().isEmpty) return null;
    try {
      final cleanPath = path.trim();
      final url =
          cleanPath.startsWith('http://') || cleanPath.startsWith('https://')
          ? cleanPath
          : '$baseUrl/image-proxy?path=${Uri.encodeComponent(cleanPath)}';
      final response = await http.get(Uri.parse(url)).timeout(_requestTimeout);
      if (response.statusCode == 200) {
        return Uint8List.fromList(response.bodyBytes);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static dynamic _safeDecode(String body, int statusCode) {
    if (body.trim().isEmpty) {
      return {
        'status': statusCode >= 200 && statusCode < 300,
        'message': statusCode >= 200 && statusCode < 300
            ? 'Berhasil'
            : 'Respons kosong dari server (HTTP $statusCode)',
      };
    }
    try {
      return jsonDecode(body);
    } catch (e) {
      return {
        'status': false,
        'message': 'Respons server tidak valid (HTTP $statusCode)',
      };
    }
  }

  static Future<String?> getToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.trim().isEmpty) return null;
      return token.trim();
    } catch (e) {
      return null;
    }
  }

  static Future<String?> getSavedUserName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_userNameKey);
      if (name == null || name.trim().isEmpty) return null;
      return name.trim();
    } catch (e) {
      return null;
    }
  }

  static Future<void> _cacheUserName(dynamic user) async {
    if (user is! Map) return;
    final name = user['name']?.toString().trim() ?? '';
    if (name.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userNameKey, name);
    } catch (_) {}
  }

  static Future<void> saveToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
    } catch (_) {}
  }

  static Future<void> removeToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove(_userNameKey);
    } catch (_) {}
  }

  static Future<String> getRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('user_role') ?? 'user';
    } catch (e) {
      return 'user';
    }
  }

  static Future<void> saveRole(String role) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_role', role);
    } catch (_) {}
  }

  static Future<void> removeRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_role');
    } catch (_) {}
  }

  static Future<Map<String, String>> _headers({bool withAuth = true}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (withAuth) {
      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  // ================= AUTH =================
  static Future<dynamic> login(String email, String password) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/login'),
            headers: await _headers(withAuth: false),
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if (res.statusCode == 200 && data is Map && data['status'] == true) {
        final token = data['token']?.toString();
        if (token != null && token.isNotEmpty) {
          await saveToken(token);
        }
        final role = data['data'] is Map
            ? data['data']['role']?.toString()
            : null;
        await saveRole(role ?? 'user');
        await _cacheUserName(data['data']);
      }
      return data;
    } on TimeoutException {
      return {
        'status': false,
        'message': 'Koneksi ke server melebihi batas waktu.',
      };
    } catch (e) {
      return {
        'status': false,
        'message': 'Gagal terhubung ke server. Pastikan API berjalan. ($e)',
      };
    }
  }

  static Future<dynamic> forgotPassword(String email) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/forgot-password'),
            headers: await _headers(withAuth: false),
            body: jsonEncode({'email': email}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } on TimeoutException {
      return {
        'status': false,
        'message': 'Koneksi ke server melebihi batas waktu.',
      };
    } catch (e) {
      return {
        'status': false,
        'message': 'Gagal terhubung ke server. Pastikan API berjalan.',
      };
    }
  }

  static Future<dynamic> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required String phone,
    required String address,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final payload = <String, dynamic>{
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
        'phone': phone,
        'address': address,
      };
      if (latitude != null && longitude != null) {
        payload['latitude'] = latitude;
        payload['longitude'] = longitude;
      }

      final res = await http
          .post(
            Uri.parse('$baseUrl/register'),
            headers: await _headers(withAuth: false),
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if ((res.statusCode == 200 || res.statusCode == 201) &&
          data is Map &&
          data['status'] == true) {
        final token = data['token']?.toString();
        if (token != null && token.isNotEmpty) {
          await saveToken(token);
        }
        final role = data['data'] is Map
            ? data['data']['role']?.toString()
            : null;
        await saveRole(role ?? 'user');
        await _cacheUserName(data['data'] ?? {'name': name});
      }
      return data;
    } on TimeoutException {
      return {
        'status': false,
        'message': 'Koneksi ke server melebihi batas waktu.',
      };
    } catch (e) {
      return {'status': false, 'message': 'Gagal terhubung ke server. ($e)'};
    }
  }

  static Future<dynamic> getProfile() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/profile'), headers: await _headers())
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if (res.statusCode == 200 && data is Map && data['status'] == true) {
        await _cacheUserName(data['user'] ?? data['data']);
      }
      return data;
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // FITUR: Update Profil (Nama, Phone, Address + Koordinat opsional)
  static Future<dynamic> updateProfile({
    required String name,
    required String phone,
    required String address,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final bodyMap = <String, dynamic>{
        'name': name,
        'phone': phone,
        'address': address,
      };
      if (latitude != null && longitude != null) {
        bodyMap['latitude'] = latitude;
        bodyMap['longitude'] = longitude;
        bodyMap['buyer_latitude'] = latitude;
        bodyMap['buyer_longitude'] = longitude;
      }

      final res = await http
          .post(
            Uri.parse('$baseUrl/profile/update'),
            headers: await _headers(),
            body: jsonEncode(bodyMap),
          )
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if (res.statusCode == 200 && data is Map && data['status'] == true) {
        await _cacheUserName(data['user'] ?? data['data'] ?? {'name': name});
      }
      return data;
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // FITUR BARU: Update Avatar (Foto Profil)
  static Future<dynamic> updateAvatar(XFile imageFile) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/profile/avatar'),
      );
      request.headers.addAll({
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      });

      final bytes = await imageFile.readAsBytes();
      final filename = imageFile.name.isNotEmpty
          ? imageFile.name
          : 'avatar.jpg';
      request.files.add(
        http.MultipartFile.fromBytes('avatar', bytes, filename: filename),
      );

      final streamedResponse = await request.send().timeout(_requestTimeout);
      final response = await http.Response.fromStream(streamedResponse);
      return _safeDecode(response.body, response.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // FITUR: Ubah Kata Sandi
  static Future<dynamic> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/change-password'),
            headers: await _headers(),
            body: jsonEncode({
              'current_password': currentPassword,
              'new_password': newPassword,
              'new_password_confirmation': newPasswordConfirmation,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<void> logout() async {
    try {
      await http
          .post(Uri.parse('$baseUrl/logout'), headers: await _headers())
          .timeout(_requestTimeout);
    } catch (_) {
    } finally {
      await removeToken();
      await removeRole();
    }
  }

  // ================= KATALOG & PRODUK =================
  static Future<dynamic> getCategories() async {
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/categories'),
            headers: await _headers(withAuth: false),
          )
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if (data is Map) return data['data'] ?? [];
      if (data is List) return data;
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<dynamic> getProducts({String? search, int? categoryId}) async {
    try {
      final queryParams = <String, String>{};
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }
      if (categoryId != null) {
        queryParams['category_id'] = categoryId.toString();
      }

      final uri = Uri.parse(
        '$baseUrl/products',
      ).replace(queryParameters: queryParams.isEmpty ? null : queryParams);
      final res = await http
          .get(uri, headers: await _headers(withAuth: false))
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if (data is Map) return data['data'] ?? [];
      if (data is List) return data;
      return [];
    } catch (e) {
      return [];
    }
  }

  // ================= TOKO & PRODUK (PENJUAL) =================
  static Future<dynamic> openShop(
    String shopName, {
    required String city,
    required String address,
    required String description,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final bodyMap = <String, dynamic>{
        'shop_name': shopName,
        'city': city,
        'address': address,
        'description': description,
      };
      if (latitude != null && longitude != null) {
        bodyMap['latitude'] = latitude;
        bodyMap['longitude'] = longitude;
      }

      final res = await http
          .post(
            Uri.parse('$baseUrl/shop'),
            headers: await _headers(),
            body: jsonEncode(bodyMap),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getMyShop() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/shop/me'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> updateShop({
    required String shopName,
    required String city,
    required String address,
    required String description,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/shop/update'),
            headers: await _headers(),
            body: jsonEncode({
              'shop_name': shopName,
              'city': city,
              'address': address,
              'description': description,
              'latitude': latitude,
              'longitude': longitude,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> addProduct({
    required int categoryId,
    required String name,
    required String description,
    required String price,
    required String stock,
    required XFile imageFile,
  }) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/products'),
      );
      request.headers.addAll({
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      });

      request.fields['category_id'] = categoryId.toString();
      request.fields['name'] = name;
      request.fields['description'] = description;
      request.fields['price'] = price;
      request.fields['stock'] = stock;

      final bytes = await imageFile.readAsBytes();
      final filename = imageFile.name.isNotEmpty
          ? imageFile.name
          : 'product.jpg';
      request.files.add(
        http.MultipartFile.fromBytes('image', bytes, filename: filename),
      );

      final streamedResponse = await request.send().timeout(_requestTimeout);
      final response = await http.Response.fromStream(streamedResponse);
      return _safeDecode(response.body, response.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> updateProduct({
    required int productId,
    int? categoryId,
    required String name,
    required String description,
    required String price,
    required String stock,
    XFile? imageFile,
  }) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/products/$productId/update'),
      );
      request.headers.addAll({
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      });

      if (categoryId != null) {
        request.fields['category_id'] = categoryId.toString();
      }
      request.fields['name'] = name;
      request.fields['description'] = description;
      request.fields['price'] = price;
      request.fields['stock'] = stock;

      if (imageFile != null) {
        final bytes = await imageFile.readAsBytes();
        final filename = imageFile.name.isNotEmpty
            ? imageFile.name
            : 'product.jpg';
        request.files.add(
          http.MultipartFile.fromBytes('image', bytes, filename: filename),
        );
      }

      final streamedResponse = await request.send().timeout(_requestTimeout);
      final response = await http.Response.fromStream(streamedResponse);
      return _safeDecode(response.body, response.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> deleteProduct(int id) async {
    try {
      final res = await http
          .delete(Uri.parse('$baseUrl/products/$id'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= KERANJANG =================
  static Future<dynamic> getCart() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/cart'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> addToCart(int productId, int qty) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/cart'),
            headers: await _headers(),
            body: jsonEncode({'product_id': productId, 'qty': qty}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> updateCartQty(int cartId, int qty) async {
    try {
      final res = await http
          .put(
            Uri.parse('$baseUrl/cart/$cartId'),
            headers: await _headers(),
            body: jsonEncode({'qty': qty}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> deleteCartItem(int cartId) async {
    try {
      final res = await http
          .delete(Uri.parse('$baseUrl/cart/$cartId'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= ALAMAT =================
  static Future<dynamic> getAddresses() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/addresses'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> createAddress({
    required String label,
    required String recipientName,
    required String phone,
    required String address,
    String? province,
    String? city,
    String? district,
    String? village,
    String? postalCode,
    double? latitude,
    double? longitude,
    bool isDefault = false,
  }) async {
    try {
      final body = <String, dynamic>{
        'label': label,
        'recipient_name': recipientName,
        'phone': phone,
        'address': address,
        'province': province,
        'city': city,
        'district': district,
        'village': village,
        'postal_code': postalCode,
        'latitude': latitude,
        'longitude': longitude,
        'is_default': isDefault,
      };
      final res = await http
          .post(
            Uri.parse('$baseUrl/addresses'),
            headers: await _headers(),
            body: jsonEncode(body),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> updateAddress(
    int id, {
    required String label,
    required String recipientName,
    required String phone,
    required String address,
    String? province,
    String? city,
    String? district,
    String? village,
    String? postalCode,
    double? latitude,
    double? longitude,
    bool isDefault = false,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/addresses/$id/update'),
            headers: await _headers(),
            body: jsonEncode({
              'label': label,
              'recipient_name': recipientName,
              'phone': phone,
              'address': address,
              'province': province,
              'city': city,
              'district': district,
              'village': village,
              'postal_code': postalCode,
              'latitude': latitude,
              'longitude': longitude,
              'is_default': isDefault,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> setDefaultAddress(int id) async {
    try {
      final res = await http
          .patch(
            Uri.parse('$baseUrl/addresses/$id/default'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> deleteAddress(int id) async {
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/addresses/$id'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= ONGKIR =================
  static Future<dynamic> estimateShipping({
    required int shopId,
    required double buyerLat,
    required double buyerLng,
    String tier = 'REGULAR',
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/shipping/estimate'),
            headers: await _headers(),
            body: jsonEncode({
              'shop_id': shopId,
              'buyer_latitude': buyerLat,
              'buyer_longitude': buyerLng,
              'tier': tier,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= WISHLIST & ULASAN =================
  static Future<dynamic> getWishlists() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/wishlists'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> addWishlist(int productId) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/wishlists'),
            headers: await _headers(),
            body: jsonEncode({'product_id': productId}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> removeWishlist(int productId) async {
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/wishlists/$productId'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getAvailableVouchers() async {
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/vouchers/available'),
            headers: await _headers(withAuth: false),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= CHECKOUT & PESANAN =================
  static Future<dynamic> checkout({
    required String paymentMethod,
    String? shippingMethod,
    double? shippingCost,
    String? shippingAddress,
    int? addressId,
    String? shippingTier,
    String? buyerNote,
    List<dynamic>? cartIds,
    double? buyerLatitude,
    double? buyerLongitude,
    List<dynamic>? shopShippings,
    List<dynamic>? selectedCartIds,
  }) async {
    try {
      final safeCost = (shippingCost ?? 0) < 0 ? 0.0 : (shippingCost ?? 0);
      final bodyMap = <String, dynamic>{
        'shipping_method': shippingMethod ?? shippingTier ?? 'REGULAR',
        'shipping_cost': safeCost,
        'payment_method': paymentMethod,
        'free_shipping': false,
      };
      if (shippingAddress != null && shippingAddress.trim().isNotEmpty) {
        bodyMap['shipping_address'] = shippingAddress.trim();
      }
      if (buyerNote != null && buyerNote.trim().isNotEmpty) {
        bodyMap['buyer_note'] = buyerNote.trim();
      }
      if (addressId != null) bodyMap['address_id'] = addressId;
      if (shippingTier != null) bodyMap['shipping_tier'] = shippingTier;
      if (buyerLatitude != null && buyerLongitude != null) {
        bodyMap['buyer_latitude'] = buyerLatitude;
        bodyMap['buyer_longitude'] = buyerLongitude;
      }
      if (shopShippings != null && shopShippings.isNotEmpty) {
        bodyMap['shop_shippings'] = shopShippings;
      }
      if (selectedCartIds != null && selectedCartIds.isNotEmpty) {
        bodyMap['cart_ids'] = selectedCartIds;
      }
      if (cartIds != null && cartIds.isNotEmpty) {
        bodyMap['cart_ids'] = cartIds;
      }

      final res = await http
          .post(
            Uri.parse('$baseUrl/checkout'),
            headers: await _headers(),
            body: jsonEncode(bodyMap),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getMyOrders() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/orders/my'), headers: await _headers())
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if (data is Map) return data['data'] ?? [];
      if (data is List) return data;
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<dynamic> editOrder(
    int orderId, {
    String? recipientName,
    String? recipientPhone,
    String? shippingAddress,
    String? shippingTier,
    String? note,
    List<dynamic>? items,
    double? buyerLatitude,
    double? buyerLongitude,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (recipientName != null && recipientName.trim().isNotEmpty) {
        payload['recipient_name'] = recipientName.trim();
      }
      if (recipientPhone != null && recipientPhone.trim().isNotEmpty) {
        payload['recipient_phone'] = recipientPhone.trim();
      }
      if (shippingAddress != null && shippingAddress.trim().isNotEmpty) {
        payload['shipping_address'] = shippingAddress.trim();
      }
      if (shippingTier != null && shippingTier.trim().isNotEmpty) {
        payload['shipping_tier'] = shippingTier.trim();
      }
      if (note != null) {
        payload['buyer_note'] = note.trim();
      }
      if (buyerLatitude != null && buyerLongitude != null) {
        payload['buyer_latitude'] = buyerLatitude;
        payload['buyer_longitude'] = buyerLongitude;
      }
      if (items != null && items.isNotEmpty) {
        payload['items'] = items;
      }

      final res = await http
          .post(
            Uri.parse('$baseUrl/orders/$orderId/edit'),
            headers: await _headers(),
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> cancelOrder(int orderId, {String? reason}) async {
    try {
      final payload = <String, dynamic>{};
      if (reason != null && reason.trim().isNotEmpty) {
        payload['cancel_reason'] = reason.trim();
      }
      final res = await http
          .post(
            Uri.parse('$baseUrl/orders/$orderId/cancel'),
            headers: await _headers(),
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> completeOrder(int orderId) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/orders/$orderId/complete'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getIncomingOrders() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/orders/incoming'), headers: await _headers())
          .timeout(_requestTimeout);
      final data = _safeDecode(res.body, res.statusCode);
      if (data is Map) return data['data'] ?? [];
      if (data is List) return data;
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<dynamic> updateOrderStatus(
    int orderId,
    String status, {
    String? trackingNumber,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/orders/$orderId/status'),
            headers: await _headers(),
            body: jsonEncode({
              'order_status': status,
              'tracking_number': trackingNumber,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= ADMIN: STATISTIK & KATEGORI =================
  static Future<dynamic> getAdminStats() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/admin/stats'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> createCategory(String name) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/admin/categories'),
            headers: await _headers(),
            body: jsonEncode({'name': name}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> updateCategory(int id, String name) async {
    try {
      final res = await http
          .put(
            Uri.parse('$baseUrl/admin/categories/$id'),
            headers: await _headers(),
            body: jsonEncode({'name': name}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> deleteCategory(int id) async {
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/admin/categories/$id'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= PUSAT BANTUAN =================
  static Future<dynamic> getMySupportTickets() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/support/tickets'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> createSupportTicket({
    required String category,
    required String subject,
    required String message,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/support/tickets'),
            headers: await _headers(),
            body: jsonEncode({
              'category': category,
              'subject': subject,
              'message': message,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getSupportTicket(int id) async {
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/support/tickets/$id'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> replySupportTicket(
    int id, {
    required String message,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/support/tickets/$id/messages'),
            headers: await _headers(),
            body: jsonEncode({'message': message}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> resolveSupportTicket(int id) async {
    try {
      final res = await http
          .patch(
            Uri.parse('$baseUrl/support/tickets/$id/resolve'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getAdminSupportTickets({String? status}) async {
    try {
      final uri = Uri.parse('$baseUrl/admin/support/tickets');
      final requestUri = status == null
          ? uri
          : uri.replace(queryParameters: {'status': status});
      final res = await http
          .get(requestUri, headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getAdminSupportTicket(int id) async {
    try {
      final res = await http
          .get(
            Uri.parse('$baseUrl/admin/support/tickets/$id'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> replyAdminSupportTicket(
    int id, {
    required String message,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/admin/support/tickets/$id/reply'),
            headers: await _headers(),
            body: jsonEncode({'message': message}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> updateAdminSupportTicketStatus(
    int id, {
    required String status,
  }) async {
    try {
      final res = await http
          .patch(
            Uri.parse('$baseUrl/admin/support/tickets/$id/status'),
            headers: await _headers(),
            body: jsonEncode({'status': status}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= ADMIN: TOKO & PESANAN =================
  static Future<dynamic> getAdminShops({String? approvalStatus}) async {
    try {
      final uri = Uri.parse('$baseUrl/admin/shops');
      final requestUri = approvalStatus == null
          ? uri
          : uri.replace(queryParameters: {'approval_status': approvalStatus});
      final res = await http
          .get(requestUri, headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> approveAdminShop(int id) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/admin/shops/$id/approve'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> rejectAdminShop(
    int id, {
    required String rejectionReason,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/admin/shops/$id/reject'),
            headers: await _headers(),
            body: jsonEncode({'rejection_reason': rejectionReason}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> updateAdminShopStatus(
    int id, {
    required bool isActive,
  }) async {
    try {
      final res = await http
          .patch(
            Uri.parse('$baseUrl/admin/shops/$id/status'),
            headers: await _headers(),
            body: jsonEncode({'is_active': isActive}),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> deleteAdminShop(int id) async {
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/admin/shops/$id'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> getAdminOrders() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/admin/orders'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> adminCancelOrder(
    int id, {
    String? cancelReason,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/admin/orders/$id/cancel'),
            headers: await _headers(),
            body: jsonEncode({
              if (cancelReason != null) 'cancel_reason': cancelReason,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> adminRefundOrder(
    int id, {
    double? refundAmount,
    String? refundReason,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/admin/orders/$id/refund'),
            headers: await _headers(),
            body: jsonEncode({
              if (refundAmount != null) 'refund_amount': refundAmount,
              if (refundReason != null) 'refund_reason': refundReason,
            }),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> deleteAdminOrder(int id) async {
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/admin/orders/$id'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  // ================= ADMIN: PENGGUNA =================
  static Future<dynamic> getAdminUsers() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/admin/users'), headers: await _headers())
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }

  static Future<dynamic> deleteAdminUser(int id) async {
    try {
      final res = await http
          .delete(
            Uri.parse('$baseUrl/admin/users/$id'),
            headers: await _headers(),
          )
          .timeout(_requestTimeout);
      return _safeDecode(res.body, res.statusCode);
    } catch (e) {
      return {'status': false, 'message': e.toString()};
    }
  }
}
