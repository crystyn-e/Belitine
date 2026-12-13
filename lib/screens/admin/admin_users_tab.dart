import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/helpers.dart';
import '../../utils/app_motion.dart';
import 'admin_theme.dart';

class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  List users = [];
  bool isLoading = true;

  static const Color primaryBlue = AdminColors.primaryBlue;
  static const Color textDark = AdminColors.ink;
  static const Color textGrey = AdminColors.muted;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future _loadUsers() async {
    setState(() => isLoading = true);
    try {
      final res = await ApiService.getAdminUsers();
      if (!mounted) return;
      setState(() {
        users = res is Map && res['data'] is List ? res['data'] : [];
        isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future _deleteUser(dynamic user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Hapus Pengguna?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Yakin ingin menghapus akun ${user['name']}? Semua data toko dan produknya juga akan terhapus secara permanen.',
          style: GoogleFonts.poppins(fontSize: 13, color: textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Batal', style: GoogleFonts.poppins(color: textGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(
              'Hapus',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => isLoading = true);
    final res = await ApiService.deleteAdminUser(user['id']);
    if (!mounted) return;

    if (res['status'] == true) {
      AppHelper.showSnack(context, 'Pengguna berhasil dihapus');
      _loadUsers();
    } else {
      AppHelper.showSnack(
        context,
        res['message'] ?? 'Gagal menghapus',
        isError: true,
      );
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : users.isEmpty
          ? _emptyState()
          : RefreshIndicator(
              onRefresh: _loadUsers,
              color: primaryBlue,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                itemCount: users.length,
                itemBuilder: (context, index) {
                  final user = users[index];
                  return AppAnimatedItem(
                    index: index,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: AdminColors.cardDecoration.copyWith(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: primaryBlue.withValues(alpha: 0.1),
                            child: Text(
                              (user['name'] ?? 'U')
                                  .toString()
                                  .substring(0, 1)
                                  .toUpperCase(),
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: primaryBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user['name']?.toString() ?? '-',
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user['email']?.toString() ?? '-',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: textGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.person_remove_rounded,
                              color: Colors.red,
                            ),
                            tooltip: 'Hapus Pengguna',
                            onPressed: () => _deleteUser(user),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.people_outline_rounded,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada pengguna',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: textGrey,
            ),
          ),
        ],
      ),
    );
  }
}
