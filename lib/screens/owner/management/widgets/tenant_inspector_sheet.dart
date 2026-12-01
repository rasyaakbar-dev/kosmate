import 'package:flutter/material.dart';

import '../../../../core/constants/room_types.dart';
import '../../../../core/constants/supabase_constants.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/complaint_response_sheet.dart';
import '../../../../core/widgets/list_controls.dart';
import '../../../../core/widgets/payment_detail_sheet.dart';
import '../../../../core/widgets/private_storage_image.dart';
import '../../../../core/widgets/zoomable_image.dart';
import '../../../../models/booking_model.dart';
import '../../../../models/complaint_model.dart';
import '../../../../models/payment_model.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class TenantInspectorSheet extends StatefulWidget {
  final BookingModel booking;
  final List<ComplaintModel> complaints;
  final List<PaymentModel> payments;
  final VoidCallback onDataChanged;
  final VoidCallback? onIssueInvoice;

  const TenantInspectorSheet({
    super.key,
    required this.booking,
    required this.complaints,
    required this.payments,
    required this.onDataChanged,
    this.onIssueInvoice,
  });

  @override
  State<TenantInspectorSheet> createState() => TenantInspectorSheetState();
}

class TenantInspectorSheetState extends State<TenantInspectorSheet> {
  final _paymentService = sl.payment;
  String _complaintFilter = 'All';
  String _paymentFilter = 'All';

  String _complaintRoomLabel(ComplaintModel complaint) {
    final roomNumber = complaint.room?.roomNumber;
    final room = roomNumber == null || roomNumber.isEmpty
        ? '${complaint.roomId}'
        : roomNumber;
    final houseName = complaint.room?.house?.houseName;
    return houseName == null || houseName.isEmpty ? room : '$houseName • $room';
  }

  String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  Widget _buildFilterChips({
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
    Map<String, String> labels = const {},
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((option) {
          final isSelected = selected == option;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(labels[option] ?? option),
              selected: isSelected,
              showCheckmark: false,
              selectedColor: AppTheme.primaryLight,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: isSelected
                    ? AppTheme.accentColor
                    : AppTheme.borderMedium,
              ),
              labelStyle: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                color: isSelected ? AppTheme.accentColor : AppTheme.textDark,
              ),
              onSelected: (_) => onSelected(option),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showComplaintResponseDialog(ComplaintModel complaint) {
    ComplaintResponseSheet.show(
      context,
      complaint,
      onUpdated: widget.onDataChanged,
    );
  }

  void _markPaymentPaid(PaymentModel payment) async {
    final receiptPath = payment.receiptPath;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Pembayaran'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (receiptPath != null && receiptPath.isNotEmpty) ...[
              PrivateStorageImage(
                bucketName: SupabaseConstants.paymentReceiptsBucket,
                path: receiptPath,
                height: 180,
              ),
              const SizedBox(height: 12),
            ] else
              const Text('Belum ada bukti pembayaran yang diunggah.'),
            Text(
              'Tandai tagihan sebesar ${Formatters.formatCurrency(payment.amount)} sebagai lunas?',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Konfirmasi sebagai Lunas'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await _paymentService.updatePaymentStatus(
          paymentId: payment.paymentId,
          status: PaymentStatus.paid,
        );
        widget.onDataChanged();
        if (mounted) {
          Navigator.of(context).pop();
        }
      } catch (_) {}
    }
  }

  Future<void> _deletePayment(PaymentModel payment) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Tagihan?'),
        content: Text(
          'Hapus tagihan sebesar ${Formatters.formatCurrency(payment.amount)} secara permanen? Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Pertahankan Tagihan'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.destructiveColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Tagihan'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await _paymentService.deletePayment(payment.paymentId, onlyUnpaid: true);
      widget.onDataChanged();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus tagihan. ${userFacingError(e)}'),
          backgroundColor: AppTheme.destructiveColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tenant = widget.booking.user;
    final avatarUrl = tenant?.avatarUrl?.trim();
    final room = widget.booking.room;
    final house = room?.house;

    final filteredComplaints = widget.complaints.where((complaint) {
      if (_complaintFilter == 'Open' &&
          complaint.status != ComplaintStatus.pending) {
        return false;
      }
      if (_complaintFilter == 'In Progress' &&
          complaint.status != ComplaintStatus.inProgress) {
        return false;
      }
      if (_complaintFilter == 'Resolved' &&
          complaint.status != ComplaintStatus.resolved) {
        return false;
      }
      if (_complaintFilter == 'Rejected' &&
          complaint.status != ComplaintStatus.rejected) {
        return false;
      }
      return true;
    }).toList();
    final complaintsByRoom = <int, List<ComplaintModel>>{};
    for (final complaint in filteredComplaints) {
      complaintsByRoom.putIfAbsent(complaint.roomId, () => []).add(complaint);
    }
    final complaintRoomIds = complaintsByRoom.keys.toList()
      ..sort((a, b) {
        final comparison = _complaintRoomLabel(complaintsByRoom[a]!.first)
            .toLowerCase()
            .compareTo(
              _complaintRoomLabel(complaintsByRoom[b]!.first).toLowerCase(),
            );
        return comparison != 0 ? comparison : a.compareTo(b);
      });
    final groupedComplaints = <ComplaintModel>[];
    for (final roomId in complaintRoomIds) {
      final roomComplaints = complaintsByRoom[roomId]!
        ..sort((a, b) => b.date.compareTo(a.date));
      groupedComplaints.addAll(roomComplaints);
    }
    final complaintEntries =
        <({String? roomLabel, ComplaintModel? complaint})>[];
    int? previousRoomId;
    for (final complaint in groupedComplaints) {
      if (complaint.roomId != previousRoomId) {
        complaintEntries.add((
          roomLabel: _complaintRoomLabel(complaint),
          complaint: null,
        ));
        previousRoomId = complaint.roomId;
      }
      complaintEntries.add((roomLabel: null, complaint: complaint));
    }

    final filteredPayments = widget.payments.where((payment) {
      if (_paymentFilter == 'Menunggu' &&
          payment.status != PaymentStatus.pending) {
        return false;
      }
      if (_paymentFilter == 'Lunas' && payment.status != PaymentStatus.paid) {
        return false;
      }
      if (_paymentFilter == 'Terlambat' &&
          payment.status != PaymentStatus.overdue) {
        return false;
      }
      return true;
    }).toList();
    final paymentsByMonth = <String, List<PaymentModel>>{};
    for (final payment in filteredPayments) {
      paymentsByMonth
          .putIfAbsent(_monthKey(payment.dueDate), () => [])
          .add(payment);
    }
    final paymentMonths = paymentsByMonth.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    final groupedPayments = <PaymentModel>[];
    for (final month in paymentMonths) {
      final monthPayments = paymentsByMonth[month]!
        ..sort((a, b) => b.dueDate.compareTo(a.dueDate));
      groupedPayments.addAll(monthPayments);
    }
    final paymentEntries = <({String? monthLabel, PaymentModel? payment})>[];
    String? previousMonth;
    for (final payment in groupedPayments) {
      final month = _monthKey(payment.dueDate);
      if (month != previousMonth) {
        paymentEntries.add((
          monthLabel: Formatters.formatMonthYear(payment.dueDate),
          payment: null,
        ));
        previousMonth = month;
      }
      paymentEntries.add((monthLabel: null, payment: payment));
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderMedium,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  children: [
                    Row(
                      children: [
                        ZoomableImage(
                          imageProvider: avatarUrl?.isNotEmpty == true
                              ? NetworkImage(avatarUrl!)
                              : null,
                          child: CircleAvatar(
                            radius: 28,
                            backgroundColor: AppTheme.primaryLight,
                            backgroundImage: avatarUrl?.isNotEmpty == true
                                ? NetworkImage(avatarUrl!)
                                : null,
                            child: avatarUrl?.isNotEmpty == true
                                ? null
                                : Text(
                                    tenant?.name.isNotEmpty == true
                                        ? tenant!.name[0].toUpperCase()
                                        : 'T',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tenant?.name ?? 'Detail Penyewa',
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.foregroundColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tenant?.email ?? 'Tidak ada email',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tenant?.phone ?? 'Tidak ada telepon',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kamar Terisi',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.accentColor,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  room?.roomNumber ??
                                      'Kamar ${widget.booking.roomId}',
                                  style: const TextStyle(
                                    fontFamily: 'Roboto',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.foregroundColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${Formatters.formatCurrency(room?.price ?? 0)} / bulan',
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${house?.houseName ?? "Rumah Kos"} • ${RoomTypes.displayName(room?.roomType ?? "Standard")}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tanggal mulai sewa: ${Formatters.formatDate(widget.booking.requestDate)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Keluhan',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.foregroundColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${filteredComplaints.length} keluhan',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildFilterChips(
                      options: const [
                        'All',
                        'Open',
                        'In Progress',
                        'Resolved',
                        'Rejected',
                      ],
                      selected: _complaintFilter,
                      labels: const {
                        'All': 'Semua',
                        'Open': 'Terbuka',
                        'In Progress': 'Sedang Diproses',
                        'Resolved': 'Selesai',
                        'Rejected': 'Ditolak',
                      },
                      onSelected: (value) => setState(() {
                        _complaintFilter = value;
                      }),
                    ),
                    const SizedBox(height: 8),
                    if (widget.complaints.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Penyewa ini belum mengajukan keluhan.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      )
                    else if (filteredComplaints.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Tidak ada keluhan yang sesuai dengan filter ini.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      )
                    else
                      ...complaintEntries.map((entry) {
                        if (entry.complaint == null) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(2, 10, 2, 6),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.meeting_room_outlined,
                                  size: 16,
                                  color: AppTheme.accentColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  entry.roomLabel!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppTheme.foregroundColor,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Divider(color: AppTheme.borderLight),
                                ),
                              ],
                            ),
                          );
                        }

                        final c = entry.complaint!;
                        final isResolved = c.status == ComplaintStatus.resolved;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isResolved
                                    ? Icons.task_alt_outlined
                                    : Icons.build_circle_outlined,
                                color: isResolved
                                    ? AppTheme.successColor
                                    : AppTheme.warningColor,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.title,
                                      style: const TextStyle(
                                        fontFamily: 'Roboto',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.foregroundColor,
                                      ),
                                    ),
                                    Text(
                                      c.description,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () =>
                                    _showComplaintResponseDialog(c),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  side: const BorderSide(
                                    color: AppTheme.borderMedium,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: Text(
                                  isResolved ? 'Lihat' : 'Tanggapi',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    const SizedBox(height: 24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Riwayat Pembayaran',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.foregroundColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.onIssueInvoice != null) ...[
                              KosMateHeaderActionButton(
                                icon: Icons.add,
                                label: 'Terbitkan Tagihan',
                                onPressed: widget.onIssueInvoice!,
                                collapseBreakpoint: 450,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              '${filteredPayments.length} tagihan',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildFilterChips(
                      options: const ['All', 'Menunggu', 'Lunas', 'Terlambat'],
                      selected: _paymentFilter,
                      labels: const {'All': 'Semua'},
                      onSelected: (value) => setState(() {
                        _paymentFilter = value;
                      }),
                    ),
                    const SizedBox(height: 8),
                    if (widget.payments.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Belum ada tagihan pembayaran.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      )
                    else if (filteredPayments.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Tidak ada tagihan yang sesuai dengan filter ini.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      )
                    else
                      ...paymentEntries.map((entry) {
                        if (entry.payment == null) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(2, 10, 2, 6),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 16,
                                  color: AppTheme.accentColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  entry.monthLabel!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppTheme.foregroundColor,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Divider(color: AppTheme.borderLight),
                                ),
                              ],
                            ),
                          );
                        }

                        final p = entry.payment!;
                        final isPaid = p.status == PaymentStatus.paid;
                        final canDelete =
                            p.status == PaymentStatus.pending ||
                            p.status == PaymentStatus.overdue;
                        return InkWell(
                          onTap: () => PaymentDetailSheet.show(
                            context,
                            p,
                            onMarkPaid: !isPaid
                                ? () => _markPaymentPaid(p)
                                : null,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      isPaid
                                          ? Icons.check_circle_outline
                                          : Icons.receipt_long_outlined,
                                      color: isPaid
                                          ? AppTheme.successColor
                                          : AppTheme.destructiveColor,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            Formatters.formatCurrency(p.amount),
                                            style: const TextStyle(
                                              fontFamily: 'Roboto',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.foregroundColor,
                                            ),
                                          ),
                                          Text(
                                            'Jatuh tempo: ${Formatters.formatDate(p.dueDate)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isPaid)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.successLight,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: const Text(
                                          'Lunas',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.successColor,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (!isPaid && canDelete) ...[
                                  const SizedBox(height: 8),
                                  const Divider(height: 1),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Wrap(
                                      spacing: 4,
                                      children: [
                                        TextButton.icon(
                                          onPressed: () => _deletePayment(p),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                          ),
                                          label: const Text('Hapus Tagihan'),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                AppTheme.destructiveColor,
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () => _markPaymentPaid(p),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                AppTheme.accentColor,
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                          child: const Text('Tandai Lunas'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
