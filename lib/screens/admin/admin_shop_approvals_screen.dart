import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/helpers.dart';
import 'admin_theme.dart';

class AdminShopApprovalsScreen extends StatefulWidget {
  const AdminShopApprovalsScreen({super.key});

  @override
  State<AdminShopApprovalsScreen> createState() =>
      _AdminShopApprovalsScreenState();
}

class _AdminShopApprovalsScreenState extends State<AdminShopApprovalsScreen> {
  List applications = [];
  final Set<int> _processingShopIds = {};
  bool isLoading = true;
  String? loadError;

  static const Color primaryBlue = AdminColors.primaryBlue;
  static const Color textDark = AdminColors.ink;
  static const Color textMuted = AdminColors.muted;

  @override
  void initState() {
    super.initState();
    _loadApplications();
  }

  Future<void> _loadApplications() async {
    setState(() {
      isLoading = true;
      loadError = null;
    });
    final response = await ApiService.getAdminShops(approvalStatus: 'pending');
    if (!mounted) return;
    if (response is Map && response['status'] == true) {
      setState(() {
        applications = response['data'] is List
            ? response['data'] as List
            : <dynamic>[];
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
        loadError = response is Map
            ? response['message']?.toString() ?? 'Gagal memuat pengajuan toko.'
            : 'Gagal memuat pengajuan toko.';
      });
    }
  }

  Future<bool> _confirmApproval(String shopName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Setujui pengajuan toko?'),
        content: Text(
          'Toko "$shopName" akan diaktifkan dan pemiliknya dapat mulai berjualan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Setujui Toko'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<String?> _askRejectionReason(String shopName) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tolak pengajuan toko?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Berikan alasan penolakan untuk "$shopName".'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Alasan penolakan',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
    controller.dispose();
    return reason;
  }

  Future<void> _processApplication({
    required Map shop,
    required bool approve,
    String? rejectionReason,
  }) async {
    final id = int.tryParse(shop['id']?.toString() ?? '');
    if (id == null) {
      AppHelper.showSnack(context, 'ID toko tidak valid.', isError: true);
      return;
    }

    setState(() => _processingShopIds.add(id));
    final response = approve
        ? await ApiService.approveAdminShop(id)
        : await ApiService.rejectAdminShop(
            id,
            rejectionReason: rejectionReason!,
          );
    if (!mounted) return;

    if (response is Map && response['status'] == true) {
      setState(() {
        applications.removeWhere(
          (item) => item is Map && item['id']?.toString() == id.toString(),
        );
      });
      AppHelper.showSnack(
        context,
        response['message']?.toString() ??
            (approve ? 'Toko berhasil disetujui.' : 'Pengajuan toko ditolak.'),
      );
    } else {
      AppHelper.showSnack(
        context,
        response is Map
            ? response['message']?.toString() ?? 'Gagal memproses pengajuan.'
            : 'Gagal memproses pengajuan.',
        isError: true,
      );
    }
    setState(() => _processingShopIds.remove(id));
  }

  Future<void> _approveShop(Map shop) async {
    final name = shop['shop_name']?.toString() ?? 'Toko';
    if (!await _confirmApproval(name) || !mounted) return;
    await _processApplication(shop: shop, approve: true);
  }

  Future<void> _rejectShop(Map shop) async {
    final name = shop['shop_name']?.toString() ?? 'Toko';
    final reason = await _askRejectionReason(name);
    if (!mounted || reason == null) return;
    if (reason.trim().isEmpty) {
      AppHelper.showSnack(
        context,
        'Alasan penolakan wajib diisi.',
        isError: true,
      );
      return;
    }
    await _processApplication(
      shop: shop,
      approve: false,
      rejectionReason: reason.trim(),
    );
  }

  Widget _applicationCard(dynamic rawShop) {
    if (rawShop is! Map) return const SizedBox.shrink();
    final shop = rawShop;
    final owner = shop['user'] is Map ? shop['user'] as Map : null;
    final shopName = shop['shop_name']?.toString() ?? 'Toko';
    final ownerName = owner?['name']?.toString() ?? 'Pemilik tidak diketahui';
    final ownerEmail = owner?['email']?.toString() ?? '';
    final ownerPhone = owner?['phone']?.toString() ?? '';
    final id = int.tryParse(shop['id']?.toString() ?? '');
    final isProcessing = id != null && _processingShopIds.contains(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: AdminColors.cardDecoration.copyWith(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: AdminColors.softBlue,
                child: Icon(Icons.storefront_rounded, color: primaryBlue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  shopName,
                  style: const TextStyle(
                    color: textDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.pending_actions_rounded,
                size: 19,
                color: AdminColors.warning,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _infoRow(Icons.person_outline_rounded, ownerName),
          if (ownerEmail.isNotEmpty) _infoRow(Icons.email_outlined, ownerEmail),
          if (ownerPhone.isNotEmpty) _infoRow(Icons.phone_outlined, ownerPhone),
          _infoRow(
            Icons.location_on_outlined,
            shop['address']?.toString() ?? shop['city']?.toString() ?? '-',
          ),
          if ((shop['description']?.toString() ?? '').trim().isNotEmpty)
            _infoRow(Icons.notes_rounded, shop['description'].toString()),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isProcessing ? null : () => _rejectShop(shop),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Tolak'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AdminColors.danger,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: isProcessing ? null : () => _approveShop(shop),
                  icon: isProcessing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Setujui'),
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, color: textMuted),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminColors.pageBackground,
      appBar: AppBar(
        title: const Text('Persetujuan Toko'),
        backgroundColor: AdminColors.pageBackground,
        surfaceTintColor: AdminColors.pageBackground,
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: isLoading ? null : _loadApplications,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      loadError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AdminColors.danger),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadApplications,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : applications.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.task_alt_rounded,
                      color: primaryBlue,
                      size: 56,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Tidak ada pengajuan yang menunggu',
                      style: TextStyle(
                        color: textDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Pengajuan toko baru akan muncul di halaman ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadApplications,
              color: primaryBlue,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                itemCount: applications.length,
                itemBuilder: (context, index) =>
                    _applicationCard(applications[index]),
              ),
            ),
    );
  }
}
