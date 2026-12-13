import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import 'help_center_screen.dart';
import 'shop_screen.dart';
import 'auth_screen.dart';
import 'edit_profile_screen.dart';
import 'change_password_screen.dart';
import 'address_book_screen.dart';
import 'wishlist_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  bool _isLoading = true;
  bool _hasShop = false;

  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color softBlueBg = Color(0xFFEFF6FF);
  static const Color pageBg = Color(0xFFF3F4F6);
  static const Color cardBg = Colors.white;
  static const Color borderColor = Color(0xFFE2E8F0);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color dangerRed = Color(0xFFDC2626);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.getProfile();
      if (!mounted) return;
      final rawUser = res is Map ? res['user'] ?? res['data'] : null;
      if (res is Map && res['status'] == true && rawUser is Map) {
        final user = Map<String, dynamic>.from(
          rawUser.map((key, value) => MapEntry(key.toString(), value)),
        );
        setState(() {
          _user = user;
          _hasShop = _user!['shop'] != null;
          _isLoading = false;
        });
      } else {
        final savedName = await ApiService.getSavedUserName();
        if (!mounted) return;
        setState(() {
          if (_user == null && savedName != null) {
            _user = {'name': savedName};
          }
          _isLoading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      final savedName = await ApiService.getSavedUserName();
      if (!mounted) return;
      setState(() {
        if (_user == null && savedName != null) {
          _user = {'name': savedName};
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _openEditProfile() async {
    if (_user == null) return;
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen(user: _user!)),
    );
    if (updated == true && mounted) {
      _loadProfile();
    }
  }

  Future<void> _openShop() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ShopScreen()),
    );
    if (mounted) {
      _loadProfile();
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Keluar Akun?',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: textDark,
          ),
        ),
        content: Text(
          'Yakin ingin keluar dari akun ini?',
          style: GoogleFonts.poppins(fontSize: 13.5, color: textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                color: textGrey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: dangerRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Keluar',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await ApiService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String userName = (_user?['name'] ?? 'Pengguna').toString().trim();
    final String displayName = userName.isNotEmpty ? userName : 'Pengguna';
    final String userEmail = (_user?['email'] ?? '').toString().trim();
    final String userPhone = (_user?['phone'] ?? '').toString().trim();
    final String userAddress = (_user?['address'] ?? '').toString().trim();
    final String initial = displayName[0].toUpperCase();
    final String? avatarPath = _user?['avatar']?.toString();

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Akun Saya',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textDark,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : RefreshIndicator(
              color: primaryBlue,
              onRefresh: _loadProfile,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                children: [
                  // Kartu Identitas Pengguna
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: primaryBlue,
                            shape: BoxShape.circle,
                            image:
                                avatarPath != null &&
                                    avatarPath.trim().isNotEmpty
                                ? DecorationImage(
                                    image: NetworkImage(
                                      ApiService.imageUrl(avatarPath),
                                    ),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: avatarPath == null || avatarPath.trim().isEmpty
                              ? Center(
                                  child: Text(
                                    initial,
                                    style: GoogleFonts.poppins(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: textDark,
                                ),
                              ),
                              if (userEmail.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  userEmail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    color: textGrey,
                                  ),
                                ),
                              ],
                              if (userPhone.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  userPhone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    color: textGrey,
                                  ),
                                ),
                              ],
                              if (userAddress.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  userAddress,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: textGrey,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _user == null ? null : _openEditProfile,
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: primaryBlue,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Daftar Menu Bersih
                  Container(
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        _buildRow(
                          icon: Icons.favorite_border_rounded,
                          title: 'Produk Favorit',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const WishlistScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: borderColor),
                        _buildRow(
                          icon: Icons.location_on_outlined,
                          title: 'Alamat Saya',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AddressBookScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: borderColor),
                        _buildRow(
                          icon: Icons.storefront_rounded,
                          title: _hasShop ? 'Toko Saya' : 'Buka Toko',
                          onTap: _openShop,
                        ),
                        const Divider(height: 1, color: borderColor),
                        _buildRow(
                          icon: Icons.lock_rounded,
                          title: 'Ubah Sandi',
                          onTap: () async {
                            final changed = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ChangePasswordScreen(),
                              ),
                            );
                            if (changed == true && mounted) {
                              _loadProfile();
                            }
                          },
                        ),
                        const Divider(height: 1, color: borderColor),
                        _buildRow(
                          icon: Icons.support_agent_rounded,
                          title: 'Pusat Bantuan',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const HelpCenterScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: borderColor),
                        _buildRow(
                          icon: Icons.logout_rounded,
                          title: 'Keluar',
                          iconColor: dangerRed,
                          titleColor: dangerRed,
                          onTap: _logout,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildRow({
    required IconData icon,
    required String title,
    Color iconColor = primaryBlue,
    Color titleColor = textDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: titleColor == dangerRed
                    ? const Color(0xFFFEF2F2)
                    : softBlueBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: titleColor == dangerRed ? dangerRed : textGrey,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
