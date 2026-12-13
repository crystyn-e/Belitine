import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';
import 'support_ticket_thread_screen.dart';

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color pageBackground = Color(0xFFF3F4F6);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color borderColor = Color(0xFFE2E8F0);

  List tickets = [];
  bool isLoading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    setState(() {
      isLoading = true;
      loadError = null;
    });
    final response = await ApiService.getMySupportTickets();
    if (!mounted) return;
    if (response is Map && response['status'] == true) {
      setState(() {
        tickets = response['data'] is List
            ? response['data'] as List
            : <dynamic>[];
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
        loadError = response is Map
            ? response['message']?.toString() ?? 'Gagal memuat tiket bantuan.'
            : 'Gagal memuat tiket bantuan.';
      });
    }
  }

  String _statusLabel(dynamic raw) {
    switch (raw?.toString()) {
      case 'in_progress':
        return 'Sedang ditangani';
      case 'resolved':
        return 'Selesai';
      default:
        return 'Menunggu admin';
    }
  }

  Color _statusColor(dynamic raw) {
    switch (raw?.toString()) {
      case 'in_progress':
        return primaryBlue;
      case 'resolved':
        return const Color(0xFF15803D);
      default:
        return const Color(0xFFD97706);
    }
  }

  String _dateLabel(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _createTicket() async {
    final ticketId = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const CreateSupportTicketScreen()),
    );
    if (!mounted || ticketId == null) return;
    await _loadTickets();
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SupportTicketThreadScreen(ticketId: ticketId),
      ),
    );
    if (mounted) await _loadTickets();
  }

  Future<void> _openTicket(dynamic rawTicket) async {
    if (rawTicket is! Map) return;
    final id = int.tryParse(rawTicket['id']?.toString() ?? '');
    if (id == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SupportTicketThreadScreen(ticketId: id),
      ),
    );
    if (mounted) await _loadTickets();
  }

  Widget _ticketCard(dynamic rawTicket) {
    if (rawTicket is! Map) return const SizedBox.shrink();
    final ticket = rawTicket;
    final status = ticket['status']?.toString() ?? 'open';
    final latestMessage = ticket['latest_message'] is Map
        ? ticket['latest_message'] as Map
        : null;
    final preview = latestMessage?['message']?.toString() ?? 'Belum ada pesan.';

    return InkWell(
      onTap: () => _openTicket(ticket),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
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
                Expanded(
                  child: Text(
                    ticket['subject']?.toString() ?? 'Tiket bantuan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: textDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel(status),
                    style: GoogleFonts.poppins(
                      color: _statusColor(status),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${ticket['category'] ?? 'Lainnya'} • ${_dateLabel(ticket['updated_at'])}',
              style: GoogleFonts.poppins(fontSize: 10, color: textMuted),
            ),
            const SizedBox(height: 8),
            Text(
              preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: textMuted,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: Text(
          'Pusat Bantuan',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: isLoading ? null : _loadTickets,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTicket,
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Hubungi Admin'),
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
                      style: const TextStyle(color: textMuted),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadTickets,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadTickets,
              color: primaryBlue,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.support_agent_rounded,
                          size: 28,
                          color: primaryBlue,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Kirim pertanyaan atau kendala. Admin akan membalas melalui tiket ini.',
                            style: GoogleFonts.poppins(
                              color: textDark,
                              fontSize: 11.5,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Riwayat bantuan',
                    style: GoogleFonts.poppins(
                      color: textDark,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (tickets.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 32,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: textMuted,
                            size: 34,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belum ada tiket bantuan',
                            style: GoogleFonts.poppins(
                              color: textDark,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tekan “Hubungi Admin” untuk mengirim pertanyaan.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              color: textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final ticket in tickets) _ticketCard(ticket),
                ],
              ),
            ),
    );
  }
}

class CreateSupportTicketScreen extends StatefulWidget {
  const CreateSupportTicketScreen({super.key});

  @override
  State<CreateSupportTicketScreen> createState() =>
      _CreateSupportTicketScreenState();
}

class _CreateSupportTicketScreenState extends State<CreateSupportTicketScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);

  static const List<String> _categories = [
    'Akun',
    'Pesanan',
    'Pembayaran',
    'Produk dan Toko',
    'Pengiriman',
    'Lainnya',
  ];

  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  String _category = _categories.first;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    final response = await ApiService.createSupportTicket(
      category: _category,
      subject: _subjectController.text.trim(),
      message: _messageController.text.trim(),
    );
    if (!mounted) return;
    if (response is Map && response['status'] == true) {
      final data = response['data'];
      final ticketId = data is Map
          ? int.tryParse(data['id']?.toString() ?? '')
          : null;
      if (ticketId == null) {
        AppHelper.showSnack(
          context,
          'Tiket terkirim, tetapi detail tiket tidak diterima dari server.',
          isError: true,
        );
        setState(() => _isSubmitting = false);
        return;
      }
      Navigator.pop(context, ticketId);
    } else {
      AppHelper.showSnack(
        context,
        response is Map
            ? response['message']?.toString() ?? 'Tiket gagal dikirim.'
            : 'Tiket gagal dikirim.',
        isError: true,
      );
      setState(() => _isSubmitting = false);
    }
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryBlue, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: const Text('Buat Tiket Bantuan'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<String>(
              value: _category,
              decoration: _decoration('Pilih kategori'),
              items: _categories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    ),
                  )
                  .toList(),
              onChanged: _isSubmitting
                  ? null
                  : (value) {
                      if (value != null) setState(() => _category = value);
                    },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _subjectController,
              maxLength: 150,
              decoration: _decoration('Contoh: Kendala pembayaran pesanan'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Judul bantuan wajib diisi.';
                }
                return null;
              },
            ),
            const SizedBox(height: 4),
            TextFormField(
              controller: _messageController,
              minLines: 5,
              maxLines: 8,
              maxLength: 3000,
              decoration: _decoration('Jelaskan pertanyaan atau kendala Anda'),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Pesan bantuan wajib diisi.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: const Text('Kirim ke Admin'),
              style: FilledButton.styleFrom(
                backgroundColor: primaryBlue,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
