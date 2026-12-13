import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/app_motion.dart';
import '../support_ticket_thread_screen.dart';
import 'admin_theme.dart';

class AdminSupportTab extends StatefulWidget {
  const AdminSupportTab({super.key});

  @override
  State<AdminSupportTab> createState() => _AdminSupportTabState();
}

class _AdminSupportTabState extends State<AdminSupportTab> {
  static const Color primaryBlue = AdminColors.primaryBlue;
  static const Color textDark = AdminColors.ink;
  static const Color textMuted = AdminColors.muted;
  static const Map<String, String> _filters = {
    'open': 'Baru',
    'in_progress': 'Diproses',
    'resolved': 'Selesai',
    'all': 'Semua',
  };

  List tickets = [];
  bool isLoading = true;
  String? loadError;
  String selectedStatus = 'open';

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
    final response = await ApiService.getAdminSupportTickets(
      status: selectedStatus == 'all' ? null : selectedStatus,
    );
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

  Future<void> _selectStatus(String status) async {
    setState(() => selectedStatus = status);
    await _loadTickets();
  }

  Future<void> _openTicket(dynamic rawTicket) async {
    if (rawTicket is! Map) return;
    final id = int.tryParse(rawTicket['id']?.toString() ?? '');
    if (id == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SupportTicketThreadScreen(ticketId: id, isAdmin: true),
      ),
    );
    if (mounted) await _loadTickets();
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
        return AdminColors.warning;
    }
  }

  String _dateLabel(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} $hour:$minute';
  }

  Widget _ticketCard(dynamic rawTicket, int index) {
    if (rawTicket is! Map) return const SizedBox.shrink();
    final ticket = rawTicket;
    final user = ticket['user'] is Map ? ticket['user'] as Map : null;
    final latestMessage = ticket['latest_message'] is Map
        ? ticket['latest_message'] as Map
        : null;
    final status = ticket['status']?.toString() ?? 'open';

    return AppAnimatedItem(
      index: index,
      child: InkWell(
        onTap: () => _openTicket(ticket),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: AdminColors.cardDecoration.copyWith(
            borderRadius: BorderRadius.circular(16),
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
                '${user?['name'] ?? 'Pengguna'} • ${ticket['category'] ?? 'Lainnya'} • ${_dateLabel(ticket['updated_at'])}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(fontSize: 10, color: textMuted),
              ),
              const SizedBox(height: 8),
              Text(
                latestMessage?['message']?.toString() ?? 'Belum ada pesan.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: textMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${ticket['messages_count'] ?? 0} pesan',
                    style: GoogleFonts.poppins(fontSize: 10, color: textMuted),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: primaryBlue,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final entry in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: selectedStatus == entry.key,
                      onSelected: (_) => _selectStatus(entry.key),
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selectedStatus == entry.key
                            ? Colors.white
                            : textMuted,
                      ),
                      selectedColor: primaryBlue,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AdminColors.line),
                      showCheckmark: false,
                    ),
                  ),
                IconButton(
                  tooltip: 'Muat ulang tiket',
                  onPressed: isLoading ? null : _loadTickets,
                  icon: const Icon(Icons.refresh_rounded, color: primaryBlue),
                ),
              ],
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: primaryBlue),
                  )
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
                          OutlinedButton(
                            onPressed: _loadTickets,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : tickets.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.support_agent_rounded,
                          size: 52,
                          color: AdminColors.muted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Tidak ada tiket ${_filters[selectedStatus]?.toLowerCase() ?? ''}.',
                          style: GoogleFonts.poppins(
                            color: textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadTickets,
                    color: primaryBlue,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                      itemCount: tickets.length,
                      itemBuilder: (context, index) =>
                          _ticketCard(tickets[index], index),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
