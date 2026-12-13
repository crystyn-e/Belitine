import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/helpers.dart';
import '../../utils/app_motion.dart';
import '../order_details_screen.dart';
import 'admin_theme.dart';

class AdminOrdersTab extends StatefulWidget {
  const AdminOrdersTab({super.key});

  @override
  State<AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends State<AdminOrdersTab> {
  List orders = [];
  bool isLoading = true;
  String selectedFilter = 'active';
  DateTimeRange? selectedDateRange;

  static const Color primaryBlue = AdminColors.primaryBlue;
  static const Color textDark = AdminColors.ink;
  static const Color textGrey = AdminColors.muted;

  static const Map<String, Color> _statusColors = {
    'pending': AdminColors.warning,
    'paid': AdminColors.warning,
    'packed': AdminColors.primaryBlue,
    'shipped': AdminColors.primaryBlue,
    'completed': AdminColors.primaryBlue,
    'cancelled': AdminColors.danger,
  };

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future _loadOrders() async {
    setState(() => isLoading = true);
    try {
      final res = await ApiService.getAdminOrders();
      if (!mounted) return;
      final data = res is Map && res['data'] is List
          ? res['data'] as List
          : (res is List ? res : <dynamic>[]);
      setState(() {
        orders = data;
        isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  List get _filteredOrders {
    final filtered = orders.where((order) {
      if (order is! Map) return false;
      final status = (order['order_status'] ?? 'pending')
          .toString()
          .toLowerCase();
      final matchesStatus = switch (selectedFilter) {
        'active' => ['pending', 'paid', 'packed'].contains(status),
        'shipped' => status == 'shipped',
        'completed' => status == 'completed',
        'cancelled' => status == 'cancelled',
        _ => true,
      };
      if (!matchesStatus) return false;
      if (selectedDateRange == null) return true;
      final createdAt = DateTime.tryParse(
        order['created_at']?.toString() ?? '',
      )?.toLocal();
      if (createdAt == null) return false;
      final start = DateTime(
        selectedDateRange!.start.year,
        selectedDateRange!.start.month,
        selectedDateRange!.start.day,
      );
      final endExclusive = DateTime(
        selectedDateRange!.end.year,
        selectedDateRange!.end.month,
        selectedDateRange!.end.day + 1,
      );
      return !createdAt.isBefore(start) && createdAt.isBefore(endExclusive);
    }).toList();

    filtered.sort((first, second) {
      final firstStatus = first['order_status']?.toString().toLowerCase();
      final secondStatus = second['order_status']?.toString().toLowerCase();
      if (selectedFilter == 'all') {
        final firstActive = ['pending', 'paid', 'packed'].contains(firstStatus);
        final secondActive = [
          'pending',
          'paid',
          'packed',
        ].contains(secondStatus);
        if (firstActive != secondActive) return firstActive ? -1 : 1;
      }
      final firstDate = DateTime.tryParse(
        first['created_at']?.toString() ?? '',
      )?.toLocal();
      final secondDate = DateTime.tryParse(
        second['created_at']?.toString() ?? '',
      )?.toLocal();
      if (firstDate == null) return secondDate == null ? 0 : 1;
      if (secondDate == null) return -1;
      return firstDate.compareTo(secondDate);
    });
    return filtered;
  }

  String _statusLabel(dynamic rawStatus, dynamic paymentStatus) {
    final status = rawStatus?.toString().toLowerCase() ?? 'pending';
    if (status == 'pending' &&
        paymentStatus?.toString().toLowerCase() == 'unpaid') {
      return 'Belum Dibayar';
    }
    switch (status) {
      case 'pending':
      case 'paid':
        return 'Perlu Diproses';
      case 'packed':
        return 'Dikemas';
      case 'shipped':
        return 'Dikirim';
      case 'completed':
        return 'Selesai';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return status.toUpperCase();
    }
  }

  String _dateLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: selectedDateRange,
    );
    if (selected != null && mounted) {
      setState(() => selectedDateRange = selected);
    }
  }

  Future<void> _openOrderDetails(dynamic rawOrder) async {
    if (rawOrder is! Map) return;
    final order = rawOrder.map((key, value) => MapEntry(key.toString(), value));
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailsScreen(
          order: Map<String, dynamic>.from(order),
          role: OrderDetailsRole.admin,
        ),
      ),
    );
    if (changed == true && mounted) {
      AppHelper.showSnack(context, 'Pesanan berhasil diperbarui.');
      await _loadOrders();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredOrders;
    const statuses = ['active', 'shipped', 'completed', 'cancelled', 'all'];
    const statusLabels = {
      'active': 'Perlu Diproses',
      'all': 'Semua',
      'shipped': 'Dikirim',
      'completed': 'Selesai',
      'cancelled': 'Dibatalkan',
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Filter Chips
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: statuses.length,
              itemBuilder: (context, index) {
                final status = statuses[index];
                final isActive = selectedFilter == status;
                final label = statusLabels[status]!;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: isActive,
                    onSelected: (val) =>
                        setState(() => selectedFilter = status),
                    labelStyle: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      color: isActive ? Colors.white : textGrey,
                    ),
                    selectedColor: primaryBlue,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: isActive ? Colors.transparent : AdminColors.line,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    showCheckmark: false,
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selectedDateRange == null
                        ? 'Semua tanggal'
                        : '${_dateLabel(selectedDateRange!.start)} – ${_dateLabel(selectedDateRange!.end)}',
                    style: GoogleFonts.poppins(fontSize: 11, color: textGrey),
                  ),
                ),
                TextButton.icon(
                  onPressed: _selectDateRange,
                  icon: const Icon(Icons.date_range_rounded, size: 17),
                  label: Text(
                    'Filter tanggal',
                    style: GoogleFonts.poppins(fontSize: 11),
                  ),
                ),
                if (selectedDateRange != null)
                  IconButton(
                    tooltip: 'Hapus filter tanggal',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => selectedDateRange = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
              ],
            ),
          ),

          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: primaryBlue),
                  )
                : RefreshIndicator(
                    onRefresh: _loadOrders,
                    color: primaryBlue,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: filtered.isEmpty ? 1 : filtered.length,
                      itemBuilder: (context, index) {
                        if (filtered.isEmpty) {
                          return SizedBox(height: 320, child: _emptyState());
                        }
                        final ord = filtered[index];
                        final status =
                            (ord['order_status']?.toString() ?? 'pending')
                                .toLowerCase();
                        final statusColor = _statusColors[status] ?? textGrey;
                        final buyer = ord['buyer'] is Map ? ord['buyer'] : null;
                        final shop = ord['shop'] is Map ? ord['shop'] : null;
                        final items = ord['items'] is List
                            ? ord['items'] as List
                            : <dynamic>[];

                        return AppAnimatedItem(
                          index: index,
                          child: InkWell(
                            onTap: () => _openOrderDetails(ord),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.all(16),
                              decoration: AdminColors.cardDecoration.copyWith(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        ord['invoice_code']?.toString() ?? '-',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: textDark,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          _statusLabel(
                                            status,
                                            ord['payment_status'],
                                          ).toUpperCase(),
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: statusColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(
                                    height: 24,
                                    color: AdminColors.line,
                                  ),

                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.storefront_rounded,
                                        size: 16,
                                        color: textGrey,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          shop?['shop_name']?.toString() ??
                                              'Toko',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                            color: textDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.person_rounded,
                                        size: 16,
                                        color: textGrey,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          buyer?['name']?.toString() ??
                                              'Pembeli',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: textGrey,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if ((ord['recipient_name']?.toString() ?? '')
                                          .isNotEmpty ||
                                      (ord['recipient_phone']?.toString() ?? '')
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.local_shipping_outlined,
                                          size: 16,
                                          color: textGrey,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Penerima: ${ord['recipient_name'] ?? '-'} • ${ord['recipient_phone'] ?? '-'}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              color: textGrey,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 16,
                                        color: textGrey,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          ord['shipping_address']?.toString() ??
                                              'Alamat belum tersedia',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            color: textGrey,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.local_shipping_outlined,
                                        size: 16,
                                        color: textGrey,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '${ord['shipping_method'] ?? 'Metode kirim -'} • Resi: ${ord['tracking_number'] ?? '-'}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            color: textGrey,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 12),
                                  ...items.take(2).map((it) {
                                    final prod = it['product'];
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${prod?['name'] ?? 'Produk'} ×${it['qty']}',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                color: textGrey,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            AppHelper.formatRupiah(it['price']),
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: textDark,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                  if (items.length > 2)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '+${items.length - 2} item lainnya',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color: textGrey,
                                        ),
                                      ),
                                    ),

                                  const Divider(
                                    height: 24,
                                    color: AdminColors.line,
                                  ),

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${ord['payment_method'] ?? '-'} • ${ord['payment_status'] ?? '-'}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: textGrey,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            DateTime.tryParse(
                                                      ord['created_at']
                                                              ?.toString() ??
                                                          '',
                                                    ) ==
                                                    null
                                                ? '-'
                                                : _dateLabel(
                                                    DateTime.parse(
                                                      ord['created_at']
                                                          .toString(),
                                                    ).toLocal(),
                                                  ),
                                            style: GoogleFonts.poppins(
                                              fontSize: 10,
                                              color: AdminColors.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        AppHelper.formatRupiah(
                                          ord['total_price'],
                                        ),
                                        style: GoogleFonts.poppins(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: primaryBlue,
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 12),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: () => _openOrderDetails(ord),
                                      icon: const Icon(
                                        Icons.open_in_new_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        'Lihat Detail',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.receipt_long_rounded,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            orders.isEmpty
                ? 'Belum ada pesanan'
                : 'Tidak ada pesanan pada filter ini',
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
