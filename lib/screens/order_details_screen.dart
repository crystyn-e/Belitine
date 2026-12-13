import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';

enum OrderDetailsRole { seller, admin }

class OrderDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  final OrderDetailsRole role;
  final Future<bool> Function(String status)? onSellerStatusUpdate;

  const OrderDetailsScreen({
    super.key,
    required this.order,
    required this.role,
    this.onSellerStatusUpdate,
  });

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color pageBackground = Color(0xFFF3F4F6);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color borderColor = Color(0xFFE2E8F0);

  bool _isBusy = false;

  String _value(dynamic value, {String fallback = '-'}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  double _amount(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _statusLabel() {
    final status = _value(
      widget.order['order_status'],
      fallback: 'pending',
    ).toLowerCase();
    final paymentStatus = _value(
      widget.order['payment_status'],
      fallback: '',
    ).toLowerCase();
    if (status == 'pending' && paymentStatus == 'unpaid') {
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

  String _dateLabel(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return '-';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} $hour:$minute';
  }

  Future<bool> _confirm(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, lanjutkan'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _runAdminAction(
    Future<dynamic> Function() request,
    String failureFallback,
  ) async {
    setState(() => _isBusy = true);
    try {
      final response = await request();
      if (!mounted) return;
      if (response is Map && response['status'] == true) {
        Navigator.pop(context, true);
      } else {
        final message = response is Map && response['message'] != null
            ? response['message'].toString()
            : failureFallback;
        AppHelper.showSnack(context, message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _sellerStatusAction(String status) async {
    final callback = widget.onSellerStatusUpdate;
    if (callback == null) return;
    setState(() => _isBusy = true);
    try {
      final updated = await callback(status);
      if (updated && mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _adminCancelOrder() async {
    final confirmed = await _confirm(
      'Batalkan pesanan?',
      'Pesanan akan dibatalkan dan stok produk dikembalikan.',
    );
    if (!confirmed || !mounted) return;
    final orderId = int.tryParse(_value(widget.order['id'], fallback: ''));
    if (orderId == null) return;
    await _runAdminAction(
      () => ApiService.adminCancelOrder(orderId),
      'Gagal membatalkan pesanan.',
    );
  }

  Future<void> _adminRefundOrder() async {
    final refundAmount = _amount(widget.order['total_price']);
    final confirmed = await _confirm(
      'Catat pengembalian dana?',
      'Nominal pengembalian: ${AppHelper.formatRupiah(refundAmount)}.',
    );
    if (!confirmed || !mounted) return;
    final orderId = int.tryParse(_value(widget.order['id'], fallback: ''));
    if (orderId == null) return;
    await _runAdminAction(
      () => ApiService.adminRefundOrder(orderId, refundAmount: refundAmount),
      'Gagal mencatat pengembalian dana.',
    );
  }

  Future<void> _adminDeleteOrder() async {
    final invoice = _value(widget.order['invoice_code']);
    final confirmed = await _confirm(
      'Hapus pesanan?',
      'Pesanan $invoice akan dihapus dari sistem.',
    );
    if (!confirmed || !mounted) return;
    final orderId = int.tryParse(_value(widget.order['id'], fallback: ''));
    if (orderId == null) return;
    await _runAdminAction(
      () => ApiService.deleteAdminOrder(orderId),
      'Gagal menghapus pesanan.',
    );
  }

  Widget _section({
    required String title,
    required List<Widget> children,
    IconData? icon,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: primaryBlue),
                const SizedBox(width: 8),
              ],
              Text(
                title,
                style: GoogleFonts.poppins(
                  color: textDark,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool emphasize = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: GoogleFonts.poppins(fontSize: 11.5, color: textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                color: textDark,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItems() {
    final items = widget.order['items'] is List
        ? widget.order['items'] as List
        : const <dynamic>[];
    if (items.isEmpty) {
      return _section(
        title: 'Produk Pesanan',
        icon: Icons.shopping_bag_outlined,
        children: [
          Text(
            'Rincian produk tidak tersedia.',
            style: GoogleFonts.poppins(fontSize: 12, color: textMuted),
          ),
        ],
      );
    }

    return _section(
      title: 'Produk Pesanan (${items.length})',
      icon: Icons.shopping_bag_outlined,
      children: [
        for (final rawItem in items)
          if (rawItem is Map)
            Builder(
              builder: (context) {
                final product = rawItem['product'] is Map
                    ? rawItem['product'] as Map
                    : const <String, dynamic>{};
                final name = _value(
                  rawItem['product_name'] ?? product['name'],
                  fallback: 'Produk',
                );
                final qty = int.tryParse(rawItem['qty']?.toString() ?? '') ?? 1;
                final price = _amount(rawItem['price'] ?? product['price']);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.inventory_2_outlined,
                          size: 19,
                          color: primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: textDark,
                              ),
                            ),
                            Text(
                              '$qty × ${AppHelper.formatRupiah(price)}',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        AppHelper.formatRupiah(price * qty),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textDark,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final status = _value(
      order['order_status'],
      fallback: 'pending',
    ).toLowerCase();
    final paymentStatus = _value(
      order['payment_status'],
      fallback: 'unpaid',
    ).toLowerCase();
    final paymentMethod = _value(order['payment_method']);
    final buyer = order['buyer'] is Map
        ? order['buyer'] as Map
        : const <String, dynamic>{};
    final shop = order['shop'] is Map
        ? order['shop'] as Map
        : const <String, dynamic>{};
    final sellerCanProcess =
        widget.role == OrderDetailsRole.seller &&
        (status == 'pending' || status == 'paid') &&
        !(paymentMethod.toUpperCase() == 'MIDTRANS' && paymentStatus != 'paid');
    final sellerCanShip =
        widget.role == OrderDetailsRole.seller && status == 'packed';
    final adminCanCancel =
        widget.role == OrderDetailsRole.admin &&
        !['completed', 'cancelled'].contains(status);
    final adminCanRefund =
        widget.role == OrderDetailsRole.admin &&
        paymentStatus == 'refund_pending';
    final buyerNote = _value(
      order['buyer_note'] ?? order['note'] ?? order['shipping_note'],
      fallback: '',
    );

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: Text(
          'Detail Pesanan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          _section(
            title: _value(order['invoice_code']),
            icon: Icons.receipt_long_outlined,
            children: [
              _infoRow('Status', _statusLabel(), emphasize: true),
              _infoRow('Dibuat', _dateLabel(order['created_at'])),
              if (widget.role == OrderDetailsRole.admin)
                _infoRow('Toko', _value(shop['shop_name'])),
              _infoRow('Pembeli', _value(buyer['name'])),
              _infoRow('Email', _value(buyer['email'])),
              _infoRow(
                'Penerima',
                _value(
                  order['recipient_name'],
                  fallback: _value(buyer['name']),
                ),
              ),
              _infoRow(
                'Telepon penerima',
                _value(
                  order['recipient_phone'],
                  fallback: _value(buyer['phone']),
                ),
              ),
              _infoRow(
                'Alamat kirim',
                _value(
                  order['shipping_address'],
                  fallback: 'Alamat belum tersedia',
                ),
              ),
            ],
          ),
          _buildItems(),
          _section(
            title: 'Pengiriman & Pembayaran',
            icon: Icons.local_shipping_outlined,
            children: [
              _infoRow('Metode kirim', _value(order['shipping_method'])),
              _infoRow(
                'Biaya kirim',
                AppHelper.formatRupiah(order['shipping_cost']),
              ),
              _infoRow(
                'Jarak',
                order['distance_km'] == null
                    ? '-'
                    : '${_value(order['distance_km'])} km',
              ),
              _infoRow('Nomor resi', _value(order['tracking_number'])),
              _infoRow('Metode bayar', paymentMethod),
              _infoRow('Status bayar', paymentStatus.toUpperCase()),
            ],
          ),
          _section(
            title: 'Catatan Pembeli',
            icon: Icons.notes_outlined,
            children: [
              Text(
                buyerNote.isEmpty
                    ? 'Tidak ada catatan dari pembeli.'
                    : buyerNote,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: buyerNote.isEmpty ? textMuted : textDark,
                ),
              ),
            ],
          ),
          _section(
            title: 'Ringkasan Pembayaran',
            icon: Icons.payments_outlined,
            children: [
              _infoRow(
                'Subtotal produk',
                AppHelper.formatRupiah(order['subtotal']),
              ),
              if (_amount(order['discount_amount']) > 0)
                _infoRow(
                  'Diskon',
                  '-${AppHelper.formatRupiah(order['discount_amount'])}',
                ),
              _infoRow(
                'Ongkir',
                AppHelper.formatRupiah(order['shipping_cost']),
              ),
              _infoRow(
                'Total dibayar',
                AppHelper.formatRupiah(order['total_price']),
                emphasize: true,
              ),
              _infoRow(
                'Komisi admin',
                AppHelper.formatRupiah(order['admin_commission_total']),
              ),
              _infoRow(
                'Pendapatan bersih toko',
                AppHelper.formatRupiah(order['seller_payout_amount']),
                emphasize: true,
              ),
            ],
          ),
          if (widget.role == OrderDetailsRole.seller &&
              (sellerCanProcess || sellerCanShip))
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: FilledButton.icon(
                onPressed: _isBusy
                    ? null
                    : () => _sellerStatusAction(
                        sellerCanProcess ? 'packed' : 'shipped',
                      ),
                icon: _isBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        sellerCanProcess
                            ? Icons.inventory_2_outlined
                            : Icons.local_shipping_outlined,
                      ),
                label: Text(
                  sellerCanProcess ? 'Proses & Kemas' : 'Input Resi & Kirim',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryBlue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ),
          if (widget.role == OrderDetailsRole.admin) ...[
            if (adminCanCancel)
              OutlinedButton.icon(
                onPressed: _isBusy ? null : _adminCancelOrder,
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Batalkan Pesanan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  minimumSize: const Size.fromHeight(46),
                ),
              ),
            if (adminCanRefund)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilledButton.icon(
                  onPressed: _isBusy ? null : _adminRefundOrder,
                  icon: const Icon(Icons.currency_exchange_rounded),
                  label: const Text('Catat Pengembalian Dana'),
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: TextButton.icon(
                onPressed: _isBusy ? null : _adminDeleteOrder,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Hapus Pesanan'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
