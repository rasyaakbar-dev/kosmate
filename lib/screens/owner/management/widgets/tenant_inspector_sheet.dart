import 'package:flutter/material.dart';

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
  final _complaintSearchController = TextEditingController();
  final _paymentSearchController = TextEditingController();

  String _complaintSearch = '';
  String _complaintFilter = 'All';
  String _complaintSortId = 'newest';
  int _complaintPage = 1;
  int _complaintPageSize = 5;

  String _paymentSearch = '';
  String _paymentFilter = 'All';
  String _paymentSortId = 'due_desc';
  int _paymentPage = 1;
  int _paymentPageSize = 5;

  @override
  void dispose() {
    _complaintSearchController.dispose();
    _paymentSearchController.dispose();
    super.dispose();
  }

  String _complaintRoomLabel(ComplaintModel complaint) {
    final roomNumber = complaint.room?.roomNumber;
    final room = roomNumber == null || roomNumber.isEmpty
        ? '${complaint.roomId}'
        : '$roomNumber';
    final houseName = complaint.room?.house?.houseName;
    return houseName == null || houseName.isEmpty ? room : '$houseName • $room';
  }

  String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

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
        title: const Text('Confirm Payment'),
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
              const Text('No receipt has been uploaded.'),
            Text(
              'Mark invoice of ${Formatters.formatCurrency(payment.amount)} as paid?',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm as Paid'),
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
        title: const Text('Delete Invoice?'),
        content: Text(
          'Permanently delete the ${Formatters.formatCurrency(payment.amount)} invoice? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Invoice'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.destructiveColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Invoice'),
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
          content: Text('Failed to delete invoice: $e'),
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

    final complaintSortOptions = [
      KosMateSortOption<ComplaintModel>(
        id: 'newest',
        label: 'Newest',
        comparator: (a, b) => b.date.compareTo(a.date),
      ),
      KosMateSortOption<ComplaintModel>(
        id: 'oldest',
        label: 'Oldest',
        comparator: (a, b) => a.date.compareTo(b.date),
      ),
      KosMateSortOption<ComplaintModel>(
        id: 'priority',
        label: 'Priority (High–Low)',
        comparator: (a, b) => b.priority.index.compareTo(a.priority.index),
      ),
      KosMateSortOption<ComplaintModel>(
        id: 'title',
        label: 'Title (A–Z)',
        comparator: (a, b) =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      ),
    ];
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
      if (_complaintSearch.isNotEmpty) {
        final query = _complaintSearch.toLowerCase();
        return complaint.title.toLowerCase().contains(query) ||
            complaint.description.toLowerCase().contains(query) ||
            _complaintRoomLabel(complaint).toLowerCase().contains(query);
      }
      return true;
    }).toList();
    final selectedComplaintSort = complaintSortOptions.firstWhere(
      (option) => option.id == _complaintSortId,
      orElse: () => complaintSortOptions.first,
    );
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
        ..sort(selectedComplaintSort.comparator);
      groupedComplaints.addAll(roomComplaints);
    }
    final complaintPaged = paginateList(
      groupedComplaints,
      _complaintPage,
      _complaintPageSize,
    );
    final complaintEntries =
        <({String? roomLabel, ComplaintModel? complaint})>[];
    int? previousRoomId;
    for (final complaint in complaintPaged.pageItems) {
      if (complaint.roomId != previousRoomId) {
        complaintEntries.add((
          roomLabel: _complaintRoomLabel(complaint),
          complaint: null,
        ));
        previousRoomId = complaint.roomId;
      }
      complaintEntries.add((roomLabel: null, complaint: complaint));
    }

    final paymentSortOptions = [
      KosMateSortOption<PaymentModel>(
        id: 'due_desc',
        label: 'Due Date (Newest)',
        comparator: (a, b) => b.dueDate.compareTo(a.dueDate),
      ),
      KosMateSortOption<PaymentModel>(
        id: 'due_asc',
        label: 'Due Date (Oldest)',
        comparator: (a, b) => a.dueDate.compareTo(b.dueDate),
      ),
      KosMateSortOption<PaymentModel>(
        id: 'amount_desc',
        label: 'Amount: High to Low',
        comparator: (a, b) => b.amount.compareTo(a.amount),
      ),
      KosMateSortOption<PaymentModel>(
        id: 'amount_asc',
        label: 'Amount: Low to High',
        comparator: (a, b) => a.amount.compareTo(b.amount),
      ),
    ];
    final filteredPayments = widget.payments.where((payment) {
      if (_paymentFilter == 'Pending' &&
          payment.status != PaymentStatus.pending) {
        return false;
      }
      if (_paymentFilter == 'Paid' && payment.status != PaymentStatus.paid) {
        return false;
      }
      if (_paymentFilter == 'Overdue' &&
          payment.status != PaymentStatus.overdue) {
        return false;
      }
      if (_paymentSearch.isNotEmpty) {
        final query = _paymentSearch.toLowerCase();
        return Formatters.formatCurrency(payment.amount)
                .toLowerCase()
                .contains(query) ||
            Formatters.formatDate(payment.dueDate).contains(query) ||
            payment.status.displayName.toLowerCase().contains(query);
      }
      return true;
    }).toList();
    final selectedPaymentSort = paymentSortOptions.firstWhere(
      (option) => option.id == _paymentSortId,
      orElse: () => paymentSortOptions.first,
    );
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
        ..sort(selectedPaymentSort.comparator);
      groupedPayments.addAll(monthPayments);
    }
    final paymentPaged = paginateList(
      groupedPayments,
      _paymentPage,
      _paymentPageSize,
    );
    final paymentEntries = <({String? monthLabel, PaymentModel? payment})>[];
    String? previousMonth;
    for (final payment in paymentPaged.pageItems) {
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
                                tenant?.name ?? 'Tenant Details',
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.foregroundColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tenant?.email ?? 'No email',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tenant?.phone ?? 'No phone',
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
                            'Occupied Room',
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
                                      'Room ${widget.booking.roomId}',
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
                                '${Formatters.formatCurrency(room?.price ?? 0)} / mo',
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
                            '${house?.houseName ?? "Boarding House"} • ${room?.roomType ?? "Standard"}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Move-in Date: ${Formatters.formatDate(widget.booking.requestDate)}',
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
                            'Complaints',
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
                          '${filteredComplaints.length} found',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    KosMateSearchField(
                      controller: _complaintSearchController,
                      hintText: 'Search complaints...',
                      fillColor: AppTheme.surfaceLight,
                      onChanged: (value) => setState(() {
                        _complaintSearch = value.trim();
                        _complaintPage = 1;
                      }),
                    ),
                    const SizedBox(height: 8),
                    KosMateFilterSortBar<ComplaintModel>(
                      filterOptions: const [
                        'All',
                        'Open',
                        'In Progress',
                        'Resolved',
                        'Rejected',
                      ],
                      selectedFilter: _complaintFilter,
                      onFilterChanged: (value) => setState(() {
                        _complaintFilter = value;
                        _complaintPage = 1;
                      }),
                      sortOptions: complaintSortOptions,
                      selectedSortId: _complaintSortId,
                      onSortChanged: (value) => setState(() {
                        _complaintSortId = value;
                        _complaintPage = 1;
                      }),
                      totalCount: filteredComplaints.length,
                      itemLabel: filteredComplaints.length == 1
                          ? 'complaint'
                          : 'complaints',
                    ),
                    const SizedBox(height: 8),
                    if (widget.complaints.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No complaints reported by this tenant.',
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
                          'No complaints match these filters.',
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
                                  isResolved ? 'View' : 'Respond',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    if (filteredComplaints.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: KosMatePaginationBar(
                          currentPage: complaintPaged.safePage,
                          totalPages: complaintPaged.totalPages,
                          totalItems: groupedComplaints.length,
                          startIndex: complaintPaged.startIndex,
                          endIndex: complaintPaged.endIndex,
                          pageSize: _complaintPageSize,
                          onPageChanged: (page) =>
                              setState(() => _complaintPage = page),
                          onPageSizeChanged: (size) => setState(() {
                            _complaintPageSize = size;
                            _complaintPage = 1;
                          }),
                        ),
                      ),
                    const SizedBox(height: 24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Payment History',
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
                                label: 'Issue Invoice',
                                onPressed: widget.onIssueInvoice!,
                                collapseBreakpoint: 450,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              '${filteredPayments.length} invoices',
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
                    KosMateSearchField(
                      controller: _paymentSearchController,
                      hintText: 'Search amount, due date, or status...',
                      fillColor: AppTheme.surfaceLight,
                      onChanged: (value) => setState(() {
                        _paymentSearch = value.trim();
                        _paymentPage = 1;
                      }),
                    ),
                    const SizedBox(height: 8),
                    KosMateFilterSortBar<PaymentModel>(
                      filterOptions: const [
                        'All',
                        'Pending',
                        'Paid',
                        'Overdue',
                      ],
                      selectedFilter: _paymentFilter,
                      onFilterChanged: (value) => setState(() {
                        _paymentFilter = value;
                        _paymentPage = 1;
                      }),
                      sortOptions: paymentSortOptions,
                      selectedSortId: _paymentSortId,
                      onSortChanged: (value) => setState(() {
                        _paymentSortId = value;
                        _paymentPage = 1;
                      }),
                      totalCount: filteredPayments.length,
                      itemLabel: filteredPayments.length == 1
                          ? 'invoice'
                          : 'invoices',
                    ),
                    const SizedBox(height: 8),
                    if (widget.payments.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No payment invoices recorded yet.',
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
                          'No invoices match these filters.',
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
                                            'Due: ${Formatters.formatDate(p.dueDate)}',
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
                                          'Paid',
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
                                          label: const Text('Delete Invoice'),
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
                                          child: const Text('Mark Paid'),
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
                    if (filteredPayments.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: KosMatePaginationBar(
                          currentPage: paymentPaged.safePage,
                          totalPages: paymentPaged.totalPages,
                          totalItems: groupedPayments.length,
                          startIndex: paymentPaged.startIndex,
                          endIndex: paymentPaged.endIndex,
                          pageSize: _paymentPageSize,
                          onPageChanged: (page) =>
                              setState(() => _paymentPage = page),
                          onPageSizeChanged: (size) => setState(() {
                            _paymentPageSize = size;
                            _paymentPage = 1;
                          }),
                        ),
                      ),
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
