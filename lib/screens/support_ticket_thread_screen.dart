import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';

class SupportTicketThreadScreen extends StatefulWidget {
  final int ticketId;
  final bool isAdmin;

  const SupportTicketThreadScreen({
    super.key,
    required this.ticketId,
    this.isAdmin = false,
  });

  @override
  State<SupportTicketThreadScreen> createState() =>
      _SupportTicketThreadScreenState();
}

class _SupportTicketThreadScreenState extends State<SupportTicketThreadScreen> {
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color pageBackground = Color(0xFFF3F4F6);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color borderColor = Color(0xFFE2E8F0);

  final TextEditingController _messageController = TextEditingController();
  Map<String, dynamic>? _ticket;
  bool _isLoading = true;
  bool _isSending = false;
  bool _isUpdatingStatus = false;
  String? _errorMessage;

  static const Map<String, String> _statusLabels = {
    'open': 'Menunggu admin',
    'in_progress': 'Sedang ditangani',
    'resolved': 'Selesai',
  };
  static const Map<String, String> _adminStatusLabels = {
    'open': 'Menunggu admin',
    'in_progress': 'Sedang ditangani',
  };

  @override
  void initState() {
    super.initState();
    _loadTicket();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  String _statusLabel(dynamic rawStatus) {
    final status = rawStatus?.toString() ?? 'open';
    return _statusLabels[status] ?? status;
  }

  String _dateLabel(dynamic rawDate) {
    final date = DateTime.tryParse(rawDate?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} $hour:$minute';
  }

  Future<void> _loadTicket() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final response = widget.isAdmin
        ? await ApiService.getAdminSupportTicket(widget.ticketId)
        : await ApiService.getSupportTicket(widget.ticketId);
    if (!mounted) return;
    if (response is Map &&
        response['status'] == true &&
        response['data'] is Map) {
      setState(() {
        _ticket = Map<String, dynamic>.from(response['data'] as Map);
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = response is Map
            ? response['message']?.toString() ?? 'Gagal memuat tiket bantuan.'
            : 'Gagal memuat tiket bantuan.';
      });
    }
  }

  Future<void> _resolveByBuyer() async {
    if (_isUpdatingStatus) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi masalah selesai?'),
        content: const Text(
          'Tiket akan ditandai selesai dan dikunci. Pastikan masalah sudah teratasi sebelum melanjutkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Belum'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, selesai'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isUpdatingStatus = true);
    try {
      final response = await ApiService.resolveSupportTicket(widget.ticketId);
      if (!mounted) return;
      if (response is Map && response['status'] == true) {
        await _loadTicket();
        if (mounted) {
          AppHelper.showSnack(
            context,
            response['message']?.toString() ?? 'Tiket ditandai selesai.',
          );
        }
      } else {
        AppHelper.showSnack(
          context,
          response is Map
              ? response['message']?.toString() ??
                    'Tiket gagal ditandai selesai.'
              : 'Tiket gagal ditandai selesai.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _isSending || _ticket?['status'] == 'resolved') {
      return;
    }
    setState(() => _isSending = true);
    final response = widget.isAdmin
        ? await ApiService.replyAdminSupportTicket(
            widget.ticketId,
            message: message,
          )
        : await ApiService.replySupportTicket(
            widget.ticketId,
            message: message,
          );
    if (!mounted) return;
    if (response is Map && response['status'] == true) {
      _messageController.clear();
      await _loadTicket();
    } else {
      AppHelper.showSnack(
        context,
        response is Map
            ? response['message']?.toString() ?? 'Pesan gagal dikirim.'
            : 'Pesan gagal dikirim.',
        isError: true,
      );
    }
    if (mounted) setState(() => _isSending = false);
  }

  Future<void> _updateStatus(String status) async {
    if (_isUpdatingStatus) return;
    setState(() => _isUpdatingStatus = true);
    try {
      final response = await ApiService.updateAdminSupportTicketStatus(
        widget.ticketId,
        status: status,
      );
      if (!mounted) return;
      if (response is Map && response['status'] == true) {
        await _loadTicket();
        if (mounted) {
          AppHelper.showSnack(
            context,
            response['message']?.toString() ?? 'Status tiket diperbarui.',
          );
        }
      } else {
        AppHelper.showSnack(
          context,
          response is Map
              ? response['message']?.toString() ??
                    'Status tiket gagal diperbarui.'
              : 'Status tiket gagal diperbarui.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'in_progress':
        return const Color(0xFF2563EB);
      case 'resolved':
        return const Color(0xFF15803D);
      default:
        return const Color(0xFFD97706);
    }
  }

  Widget _buildMessage(dynamic rawMessage) {
    if (rawMessage is! Map) return const SizedBox.shrink();
    final role = rawMessage['sender_role']?.toString() ?? 'user';
    final isMine = widget.isAdmin ? role == 'admin' : role != 'admin';
    final sender = rawMessage['sender'] is Map
        ? rawMessage['sender'] as Map
        : null;
    final senderName = isMine
        ? (widget.isAdmin ? 'Admin' : 'Anda')
        : (sender?['name']?.toString() ?? 'Admin');

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isMine ? primaryBlue : Colors.white,
            borderRadius: BorderRadius.circular(16).copyWith(
              bottomRight: isMine ? const Radius.circular(4) : null,
              bottomLeft: isMine ? null : const Radius.circular(4),
            ),
            border: isMine ? null : Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                senderName,
                style: GoogleFonts.poppins(
                  color: isMine ? Colors.white70 : primaryBlue,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                rawMessage['message']?.toString() ?? '',
                style: GoogleFonts.poppins(
                  color: isMine ? Colors.white : textDark,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 5),
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  _dateLabel(rawMessage['created_at']),
                  style: GoogleFonts.poppins(
                    color: isMine ? Colors.white70 : textMuted,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    final status = ticket?['status']?.toString() ?? 'open';
    final isResolved = status == 'resolved';
    final messages = ticket?['messages'] is List
        ? ticket!['messages'] as List
        : const <dynamic>[];
    final user = ticket?['user'] is Map ? ticket!['user'] as Map : null;
    final lastMessage = messages.isEmpty ? null : messages.last;
    final canConfirmResolution =
        !widget.isAdmin &&
        !isResolved &&
        lastMessage is Map &&
        lastMessage['sender_role'] == 'admin';

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: Text(
          ticket?['subject']?.toString() ?? 'Tiket Bantuan',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          if (widget.isAdmin && ticket != null) ...[
            IconButton(
              tooltip: 'Muat ulang pesan',
              onPressed: _isLoading ? null : _loadTicket,
              icon: const Icon(Icons.refresh_rounded),
            ),
            PopupMenuButton<String>(
              tooltip: 'Ubah status tiket',
              onSelected: _updateStatus,
              itemBuilder: (context) => [
                for (final entry in _adminStatusLabels.entries)
                  PopupMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              icon: const Icon(Icons.more_vert_rounded),
            ),
          ] else
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: _isLoading ? null : _loadTicket,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : _errorMessage != null || ticket == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _errorMessage ?? 'Tiket bantuan tidak ditemukan.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: textMuted),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadTicket,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _statusColor(
                                status,
                              ).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _statusLabel(status),
                              style: GoogleFonts.poppins(
                                color: _statusColor(status),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            ticket['category']?.toString() ?? 'Lainnya',
                            style: GoogleFonts.poppins(
                              color: textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      if (widget.isAdmin && user != null) ...[
                        const SizedBox(height: 7),
                        Text(
                          '${user['name'] ?? 'Pengguna'} • ${user['email'] ?? ''}',
                          style: GoogleFonts.poppins(
                            color: textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: messages.isEmpty
                      ? const Center(
                          child: Text('Belum ada pesan di tiket ini.'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                          itemCount: messages.length,
                          itemBuilder: (context, index) =>
                              _buildMessage(messages[index]),
                        ),
                ),
                if (isResolved)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    color: const Color(0xFFF0FDF4),
                    child: Text(
                      widget.isAdmin
                          ? 'Tiket selesai dan dikunci. Ubah status tiket sebelum membalas.'
                          : 'Tiket selesai dan dikunci. Untuk kendala baru, buat tiket bantuan baru dari Pusat Bantuan.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF15803D),
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                if (canConfirmResolution)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _isUpdatingStatus ? null : _resolveByBuyer,
                        icon: _isUpdatingStatus
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('Konfirmasi Masalah Selesai'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(44),
                        ),
                      ),
                    ),
                  ),
                if (!isResolved)
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              minLines: 1,
                              maxLines: 4,
                              maxLength: 3000,
                              decoration: InputDecoration(
                                hintText: 'Tulis balasan...',
                                counterText: '',
                                filled: true,
                                fillColor: pageBackground,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _isSending ? null : _sendMessage,
                            icon: _isSending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded, size: 19),
                            style: IconButton.styleFrom(
                              backgroundColor: primaryBlue,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
