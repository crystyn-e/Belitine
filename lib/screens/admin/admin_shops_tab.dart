import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/helpers.dart';
import '../../utils/app_motion.dart';
import 'admin_shop_approvals_screen.dart';
import 'admin_theme.dart';

class AdminShopsTab extends StatefulWidget {
  const AdminShopsTab({super.key});

  @override
  State<AdminShopsTab> createState() => _AdminShopsTabState();
}

class _AdminShopsTabState extends State<AdminShopsTab> {
  List shops = [];
  bool isLoading = true;
  String searchQuery = '';

  static const Color mainBlue = AdminColors.primaryBlue;
  static const Color skyBlue = AdminColors.primaryBlue;
  static const Color softBlueBg = AdminColors.softBlue;
  static const Color activeBlue = AdminColors.primaryBlue;
  static const Color inactiveRed = AdminColors.danger;

  @override
  void initState() {
    super.initState();
    _loadShops();
  }

  Future _loadShops() async {
    setState(() => isLoading = true);
    try {
      final res = await ApiService.getAdminShops();
      if (!mounted) return;
      final data = res is Map && res['data'] is List
          ? res['data'] as List
          : (res is List ? res : <dynamic>[]);
      setState(() {
        shops = data;
        isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  List get _filteredShops {
    if (searchQuery.trim().isEmpty) return shops;
    final q = searchQuery.toLowerCase();
    return shops.where((s) {
      final name = (s['shop_name'] ?? '').toString().toLowerCase();
      final city = (s['city'] ?? '').toString().toLowerCase();
      final owner = (s['user']?['name'] ?? '').toString().toLowerCase();
      return name.contains(q) || city.contains(q) || owner.contains(q);
    }).toList();
  }

  bool _isShopActive(dynamic shop) {
    if (shop is! Map) return false;

    final value = shop['is_active'];
    if (value is bool) return value;
    if (value is num) return value != 0;

    final normalizedValue = value?.toString().trim().toLowerCase();
    return normalizedValue == '1' ||
        normalizedValue == 'true' ||
        normalizedValue == 'active';
  }

  String _approvalStatus(dynamic shop) {
    if (shop is! Map) return 'pending';
    return (shop['approval_status'] ?? 'pending').toString().toLowerCase();
  }

  Future<void> _openApprovals() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => const AdminShopApprovalsScreen(),
      ),
    );
    if (mounted) await _loadShops();
  }

  Future<void> _toggleShopStatus(dynamic shop) async {
    if (shop is! Map) {
      AppHelper.showSnack(context, 'Data toko tidak valid', isError: true);
      return;
    }
    if (_approvalStatus(shop) != 'approved') {
      AppHelper.showSnack(
        context,
        'Pengajuan toko harus disetujui sebelum statusnya dapat diubah.',
        isError: true,
      );
      return;
    }
    final id = int.tryParse(shop['id']?.toString() ?? '');
    if (id == null) {
      AppHelper.showSnack(context, 'ID toko tidak valid', isError: true);
      return;
    }

    final isActive = _isShopActive(shop);
    final nextIsActive = !isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(nextIsActive ? 'Aktifkan toko?' : 'Nonaktifkan toko?'),
        content: Text(
          nextIsActive
              ? 'Toko "${shop['shop_name']}" akan kembali dapat menerima pesanan.'
              : 'Toko "${shop['shop_name']}" tidak akan terlihat oleh pembeli dan tidak dapat menerima pesanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: nextIsActive ? activeBlue : inactiveRed,
              foregroundColor: Colors.white,
            ),
            child: Text(nextIsActive ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => isLoading = true);
    try {
      final res = await ApiService.updateAdminShopStatus(
        id,
        isActive: nextIsActive,
      );
      if (!mounted) return;
      if (res is Map && res['status'] == true) {
        setState(() {
          final index = shops.indexWhere(
            (item) =>
                item is Map && int.tryParse(item['id']?.toString() ?? '') == id,
          );
          if (index != -1) shops[index]['is_active'] = nextIsActive;
        });
        AppHelper.showSnack(
          context,
          nextIsActive
              ? 'Toko berhasil diaktifkan'
              : 'Toko berhasil dinonaktifkan',
        );
      } else {
        AppHelper.showSnack(
          context,
          res is Map
              ? res['message']?.toString() ?? 'Gagal memperbarui status toko'
              : 'Gagal memperbarui status toko',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        AppHelper.showSnack(
          context,
          'Gagal memperbarui status toko: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredShops;
    final pendingCount = shops
        .where((shop) => _approvalStatus(shop) == 'pending')
        .length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: AdminColors.line),
                boxShadow: AdminColors.cardDecoration.boxShadow,
              ),
              child: TextField(
                onChanged: (val) => setState(() => searchQuery = val),
                decoration: const InputDecoration(
                  hintText: 'Cari toko atau pemilik',
                  hintStyle: TextStyle(fontSize: 13, color: AdminColors.muted),
                  prefixIcon: Icon(Icons.search, color: mainBlue, size: 20),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 11),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.storefront, size: 14, color: mainBlue),
                const SizedBox(width: 6),
                Text(
                  '${filtered.length} toko terdaftar',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AdminColors.muted,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 5, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openApprovals,
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: Text(
                  pendingCount > 0
                      ? 'Konfirmasi toko • $pendingCount menunggu'
                      : 'Halaman persetujuan toko',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: mainBlue,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AdminColors.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: mainBlue),
                  )
                : filtered.isEmpty
                ? _emptyState()
                : RefreshIndicator(
                    onRefresh: _loadShops,
                    color: mainBlue,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) => AppAnimatedItem(
                        index: index,
                        child: _shopCard(filtered[index]),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _shopCard(dynamic shop) {
    final owner = shop['user'] is Map ? shop['user'] : null;
    final shopName = shop['shop_name']?.toString() ?? 'Toko';
    final city = shop['city']?.toString() ?? '-';
    final description = shop['description']?.toString() ?? '';
    final ownerName = owner?['name']?.toString() ?? '-';
    final ownerEmail = owner?['email']?.toString() ?? '';
    final isActive = _isShopActive(shop);
    final approvalStatus = _approvalStatus(shop);
    final isPending = approvalStatus == 'pending';
    final isApproved = approvalStatus == 'approved';
    final statusColor = isPending
        ? AdminColors.warning
        : approvalStatus == 'rejected' || !isActive
        ? inactiveRed
        : activeBlue;
    final statusLabel = isPending
        ? 'Menunggu persetujuan'
        : approvalStatus == 'rejected'
        ? 'Pengajuan ditolak'
        : isActive
        ? 'Toko aktif'
        : 'Toko dinonaktifkan';
    final productCount = (shop['products'] is List)
        ? (shop['products'] as List).length
        : 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: AdminColors.cardDecoration.copyWith(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [mainBlue, skyBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shopName,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AdminColors.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: AdminColors.muted,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AdminColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: softBlueBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$productCount produk',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: mainBlue,
                  ),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: const TextStyle(
                fontSize: 12,
                color: AdminColors.muted,
                height: 1.4,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AdminColors.pageBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 12,
                  backgroundColor: mainBlue,
                  child: Icon(Icons.person, size: 14, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ownerName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AdminColors.ink,
                        ),
                      ),
                      if (ownerEmail.isNotEmpty)
                        Text(
                          ownerEmail,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AdminColors.muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                isPending
                    ? Icons.pending_actions_rounded
                    : approvalStatus == 'rejected'
                    ? Icons.cancel_outlined
                    : isActive
                    ? Icons.check_circle_rounded
                    : Icons.pause_circle_rounded,
                size: 16,
                color: statusColor,
              ),
              const SizedBox(width: 6),
              Text(
                statusLabel,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isPending
                  ? _openApprovals
                  : isApproved
                  ? () => _toggleShopStatus(shop)
                  : null,
              icon: Icon(
                isPending
                    ? Icons.fact_check_outlined
                    : isActive
                    ? Icons.pause_circle_outline_rounded
                    : Icons.check_circle_outline_rounded,
              ),
              label: Text(
                isPending
                    ? 'Proses persetujuan'
                    : approvalStatus == 'rejected'
                    ? 'Pengajuan ditolak'
                    : isActive
                    ? 'Nonaktifkan toko'
                    : 'Aktifkan toko',
              ),
              style: FilledButton.styleFrom(
                foregroundColor: isPending
                    ? AdminColors.warning
                    : isActive
                    ? inactiveRed
                    : activeBlue,
                backgroundColor: isPending
                    ? AdminColors.warningBackground
                    : isActive
                    ? AdminColors.dangerBackground
                    : AdminColors.softBlue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: softBlueBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.storefront_outlined,
                size: 40,
                color: mainBlue,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum ada toko',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AdminColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Toko yang dibuka pengguna akan tampil di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AdminColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
