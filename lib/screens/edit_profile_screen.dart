import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import 'map_picker_screen.dart';

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  const EditProfileScreen({super.key, required this.user});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  double? _latitude;
  double? _longitude;

  bool _isSaving = false;
  bool _isUploadingAvatar = false;

  String? _avatarPath;
  int _avatarKey = 0;

  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _nameCtrl.text = widget.user['name']?.toString() ?? '';
    _phoneCtrl.text = widget.user['phone']?.toString() ?? '';
    _addressCtrl.text = widget.user['address']?.toString() ?? '';
    _latitude = double.tryParse(widget.user['latitude']?.toString() ?? '');
    _longitude = double.tryParse(widget.user['longitude']?.toString() ?? '');
    _avatarPath = widget.user['avatar']?.toString();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<Uint8List?> _loadAvatarBytes() async {
    final path = _avatarPath;
    if (path == null || path.trim().isEmpty) return null;
    try {
      final dynamic raw = await ApiService.getImageBytes(path.trim());
      if (raw is Uint8List) return raw;
      if (raw is List<int>) return Uint8List.fromList(raw);
      if (raw is List) {
        return Uint8List.fromList(raw.map((e) => e as int).toList());
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    return <String, dynamic>{};
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 50,
        maxWidth: 800,
        maxHeight: 800,
      );

      if (picked == null) return;

      setState(() => _isUploadingAvatar = true);
      final dynamic rawRes = await ApiService.updateAvatar(picked);
      final res = _asMap(rawRes);

      if (!mounted) return;
      setState(() => _isUploadingAvatar = false);

      if (res['status'] == true) {
        final updatedUser = _asMap(res['user'] ?? res['data']);
        AppHelper.showSnack(context, 'Foto profil berhasil diperbarui!');
        setState(() {
          if (updatedUser['avatar'] != null &&
              updatedUser['avatar'].toString().trim().isNotEmpty) {
            _avatarPath = updatedUser['avatar'].toString().trim();
          }
          _avatarKey++;
        });
      } else {
        AppHelper.showSnack(
          context,
          res['message']?.toString() ?? 'Gagal mengunggah foto',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        AppHelper.showSnack(context, 'Koneksi terputus: $e', isError: true);
      }
    }
  }

  Future<void> _saveProfile() async {
    if (_nameCtrl.text.trim().isEmpty) {
      AppHelper.showSnack(context, 'Nama wajib diisi', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final dynamic rawRes = await ApiService.updateProfile(
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
      );
      final res = _asMap(rawRes);

      if (!mounted) return;
      setState(() => _isSaving = false);

      if (res['status'] == true) {
        AppHelper.showSnack(context, 'Profil berhasil diperbarui!');
        Navigator.pop(context, true);
      } else {
        AppHelper.showSnack(
          context,
          res['message']?.toString() ?? 'Gagal memperbarui profil',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        AppHelper.showSnack(
          context,
          'Gagal terhubung ke server. Pastikan Laravel menyala.',
          isError: true,
        );
      }
    }
  }

  Widget _buildInitialAvatar() {
    final initial = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()[0].toUpperCase()
        : 'U';
    return Center(
      child: Text(
        initial,
        style: GoogleFonts.poppins(
          fontSize: 40,
          fontWeight: FontWeight.bold,
          color: primaryBlue,
        ),
      ),
    );
  }

  Widget _buildAvatarBody() {
    if (_avatarPath == null || _avatarPath!.trim().isEmpty) {
      return _buildInitialAvatar();
    }

    return ClipOval(
      key: ValueKey('avatar_$_avatarKey'),
      child: FutureBuilder<Uint8List?>(
        future: _loadAvatarBytes(),
        builder: (BuildContext context, AsyncSnapshot<Uint8List?> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          }
          final bytes = snapshot.data;
          if (snapshot.hasData && bytes != null && bytes.isNotEmpty) {
            return Image.memory(
              bytes,
              fit: BoxFit.cover,
              width: 100,
              height: 100,
            );
          }
          return _buildInitialAvatar();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: textDark),
        title: Text(
          'Edit Profil',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: textDark,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ==========================================
            // AVATAR & UPLOAD FOTO
            // ==========================================
            Center(
              child: GestureDetector(
                onTap: _isUploadingAvatar ? null : _pickAndUploadAvatar,
                child: Stack(
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: primaryBlue.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: primaryBlue.withValues(alpha: 0.3),
                          width: 2,
                        ),
                      ),
                      child: _buildAvatarBody(),
                    ),
                    if (_isUploadingAvatar)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.4),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: primaryBlue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Ketuk foto untuk mengubah',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: textGrey,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 32),

            // ==========================================
            // FORM INPUT
            // ==========================================
            _buildSoftInput(
              controller: _nameCtrl,
              label: 'Nama Lengkap',
              icon: Icons.person_rounded,
            ),
            const SizedBox(height: 16),
            _buildSoftInput(
              controller: _phoneCtrl,
              label: 'Nomor HP',
              icon: Icons.phone_rounded,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),

            // ==========================================
            // GANTI INPUT ALAMAT MENJADI TOMBOL PILIH ALAMAT
            // ==========================================
            InkWell(
              onTap: () async {
                final selectedAddress = await Navigator.push<MapLocation>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MapPickerScreen(
                      initialLatitude: _latitude,
                      initialLongitude: _longitude,
                      initialAddress: _addressCtrl.text,
                    ),
                  ),
                );
                if (selectedAddress != null) {
                  setState(() {
                    _addressCtrl.text = selectedAddress.address;
                    _latitude = selectedAddress.latitude;
                    _longitude = selectedAddress.longitude;
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_rounded, color: primaryBlue),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _addressCtrl.text.isEmpty
                            ? 'Pilih Alamat Lengkap'
                            : _addressCtrl.text,
                        style: GoogleFonts.poppins(
                          color: _addressCtrl.text.isEmpty
                              ? textGrey
                              : textDark,
                          fontWeight: _addressCtrl.text.isEmpty
                              ? FontWeight.w400
                              : FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: textGrey,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // ==========================================
            // TOMBOL SIMPAN
            // ==========================================
            Container(
              height: 55,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: primaryBlue.withValues(alpha: 0.4),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
                gradient: const LinearGradient(
                  colors: [AppColors.primaryBlue, primaryBlue],
                ),
              ),
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        'SIMPAN PERUBAHAN',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoftInput({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: GoogleFonts.poppins(color: textDark, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(
          color: textGrey,
          fontWeight: FontWeight.w500,
        ),
        prefixIcon: Icon(icon, color: primaryBlue),
        filled: true,
        fillColor: const Color(0xFFF3F4F6),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: primaryBlue, width: 2),
        ),
      ),
    );
  }
}
