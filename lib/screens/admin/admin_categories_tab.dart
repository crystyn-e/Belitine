import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/helpers.dart';
import '../../utils/app_motion.dart';
import 'admin_theme.dart';

class AdminCategoriesTab extends StatefulWidget {
  const AdminCategoriesTab({super.key});

  @override
  State<AdminCategoriesTab> createState() => _AdminCategoriesTabState();
}

class _AdminCategoriesTabState extends State<AdminCategoriesTab> {
  List categories = [];
  bool isLoading = true;
  bool isSaving = false;

  static const Color mainBlue = AdminColors.primaryBlue;
  static const Color skyBlue = AdminColors.primaryBlue;
  static const Color softBlueBg = AdminColors.softBlue;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future _loadCategories() async {
    setState(() => isLoading = true);
    try {
      final data = await ApiService.getCategories();
      if (mounted) {
        setState(() {
          categories = data is List ? data : [];
          isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future _showFormDialog({Map? existing}) async {
    final nameCtrl = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          existing == null ? 'Tambah Kategori' : 'Edit Kategori',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: nameCtrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Nama Kategori',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: mainBlue, width: 1.8),
              ),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: mainBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              Navigator.pop(ctx, true);
            },
            child: Text(existing == null ? 'Tambah' : 'Simpan'),
          ),
        ],
      ),
    );

    if (result != true) return;

    setState(() => isSaving = true);
    try {
      dynamic res;
      if (existing == null) {
        res = await ApiService.createCategory(nameCtrl.text.trim());
      } else {
        res = await ApiService.updateCategory(
          existing['id'],
          nameCtrl.text.trim(),
        );
      }
      if (!mounted) return;
      if (res['status'] == true) {
        AppHelper.showSnack(
          context,
          existing == null
              ? 'Kategori berhasil ditambahkan'
              : 'Kategori berhasil diperbarui',
        );
        _loadCategories();
      } else {
        AppHelper.showSnack(
          context,
          res['message'] ?? 'Gagal menyimpan kategori',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Future _deleteCategory(Map cat) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Kategori?'),
        content: Text(
          'Yakin ingin menghapus "${cat['name']}"? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final res = await ApiService.deleteCategory(cat['id']);
    if (!mounted) return;
    if (res['status'] == true) {
      AppHelper.showSnack(context, 'Kategori dihapus');
      _loadCategories();
    } else {
      AppHelper.showSnack(
        context,
        res['message'] ?? 'Gagal menghapus kategori',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Menggunakan Stack alih-alih Scaffold
    return Stack(
      children: [
        // Konten Utama
        if (isLoading)
          const Center(child: CircularProgressIndicator(color: mainBlue))
        else if (categories.isEmpty)
          _emptyState()
        else
          RefreshIndicator(
            onRefresh: _loadCategories,
            color: mainBlue,
            child: ListView.builder(
              // Padding bawah diperbesar menjadi 120 agar tidak tertutup FAB
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 120),
              itemCount: categories.length,
              itemBuilder: (context, index) {
                final cat = categories[index];
                return AppAnimatedItem(
                  index: index,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: AdminColors.cardDecoration.copyWith(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [mainBlue, skyBlue],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.category_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    title: Text(
                      cat['name']?.toString() ?? '-',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AdminColors.ink,
                      ),
                    ),
                    subtitle: Text(
                      'ID: ${cat['id']}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AdminColors.muted,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: mainBlue,
                            size: 20,
                          ),
                          onPressed: isSaving
                              ? null
                              : () => _showFormDialog(existing: cat),
                          tooltip: 'Edit',
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AdminColors.danger,
                            size: 20,
                          ),
                          onPressed: isSaving
                              ? null
                              : () => _deleteCategory(cat),
                          tooltip: 'Hapus',
                        ),
                      ],
                    ),
                    ),
                  ),
                );
              },
            ),
          ),

        // Tombol Tambah (FAB) diatur posisinya secara manual
        Positioned(
          right: 16,
          bottom: 110, // Dinaikkan agar tidak tertutup bottom navigation bar
          child: FloatingActionButton.extended(
            backgroundColor: mainBlue,
            foregroundColor: Colors.white,
            onPressed: isSaving ? null : () => _showFormDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Kategori'),
          ),
        ),
      ],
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
                Icons.category_outlined,
                size: 40,
                color: mainBlue,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum ada kategori',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AdminColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tambahkan kategori pertama untuk\nmemudahkan pengelompokan produk.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AdminColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
