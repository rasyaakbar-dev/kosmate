import 'package:flutter/material.dart';

import '../../../../core/constants/supabase_constants.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/list_controls.dart';
import '../../../../core/widgets/payment_detail_sheet.dart';
import '../../../../core/widgets/private_storage_image.dart';
import '../../../../models/payment_model.dart';

class OwnerPaymentsSheet extends StatefulWidget {
  final List<PaymentModel> payments;
  final VoidCallback onPaymentUpdated;
  final VoidCallback? onIssueInvoice;

  const OwnerPaymentsSheet({
    super.key,
    required this.payments,
    required this.onPaymentUpdated,
    this.onIssueInvoice,
  });

  @override
  State<OwnerPaymentsSheet> createState() => OwnerPaymentsSheetState();
}

class OwnerPaymentsSheetState extends State<OwnerPaymentsSheet> {
  final _paymentService = sl.payment;
  final _searchController = TextEditingController();
  String _selectedFilter = 'All';
  String _selectedYear = 'all';
  String _selectedMonth = 'all';
  String _search = '';
  String _sortId = 'due_desc';
  int _page = 1;
  int _pageSize = 10;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _markPaid(PaymentModel payment) async {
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
        widget.onPaymentUpdated();
        if (mounted) Navigator.pop(context);
      } catch (_) {}
    }
  }

  Future<void> _deletePayment(PaymentModel payment) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Invoice?'),
        content: Text(
          'Permanently delete the ${Formatters.formatCurrency(payment.amount)} invoice for ${payment.user?.name ?? 'this tenant'}? This cannot be undone.',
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
      widget.onPaymentUpdated();
      if (mounted) Navigator.pop(context);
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
    final years = widget.payments
        .map((payment) => payment.dueDate.year.toString())
        .toSet()
        .toList();
    if (_selectedYear != 'all' && !years.contains(_selectedYear)) {
      years.add(_selectedYear);
    }
    years.sort((a, b) => b.compareTo(a));
    final sortOptions = [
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
      KosMateSortOption<PaymentModel>(
        id: 'tenant_asc',
        label: 'Tenant (A–Z)',
        comparator: (a, b) => (a.user?.name ?? '').toLowerCase().compareTo(
          (b.user?.name ?? '').toLowerCase(),
        ),
      ),
    ];

    final filtered = widget.payments.where((p) {
      if (_selectedFilter == 'Pending' && p.status != PaymentStatus.pending) {
        return false;
      }
      if (_selectedFilter == 'Paid' && p.status != PaymentStatus.paid) {
        return false;
      }
      if (_selectedFilter == 'Overdue' && p.status != PaymentStatus.overdue) {
        return false;
      }
      if (_selectedYear != 'all' &&
          p.dueDate.year.toString() != _selectedYear) {
        return false;
      }
      if (_selectedMonth != 'all' &&
          p.dueDate.month.toString() != _selectedMonth) {
        return false;
      }

      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final name = p.user?.name.toLowerCase() ?? '';
        final room = p.room?.roomNumber.toLowerCase() ?? '';
        return name.contains(q) || room.contains(q);
      }
      return true;
    }).toList();

    final selectedSort = sortOptions.firstWhere(
      (s) => s.id == _sortId,
      orElse: () => sortOptions.first,
    );
    final paymentsByMonth = <String, List<PaymentModel>>{};
    for (final payment in filtered) {
      paymentsByMonth
          .putIfAbsent(_monthKey(payment.dueDate), () => [])
          .add(payment);
    }

    final orderedMonths = paymentsByMonth.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    final groupedPayments = <PaymentModel>[];
    for (final month in orderedMonths) {
      final monthPayments = paymentsByMonth[month]!
        ..sort(selectedSort.comparator);
      groupedPayments.addAll(monthPayments);
    }

    final paged = paginateList(groupedPayments, _page, _pageSize);
    final entries = <({String? monthLabel, PaymentModel? payment})>[];
    String? previousMonth;
    for (final payment in paged.pageItems) {
      final month = _monthKey(payment.dueDate);
      if (month != previousMonth) {
        entries.add((
          monthLabel: Formatters.formatMonthYear(payment.dueDate),
          payment: null,
        ));
        previousMonth = month;
      }
      entries.add((monthLabel: null, payment: payment));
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
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'All Invoices & Payments',
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 18,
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
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: AppTheme.textMuted,
                          ),
                          onPressed: () => Navigator.pop(context),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: KosMateSearchField(
                  controller: _searchController,
                  hintText: 'Search tenant or room...',
                  fillColor: AppTheme.surfaceLight,
                  onChanged: (val) => setState(() {
                    _search = val.trim();
                    _page = 1;
                  }),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildDateFilter(
                        value: _selectedYear,
                        hint: 'All years',
                        options: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text('All years'),
                          ),
                          ...years.map(
                            (year) => DropdownMenuItem(
                              value: year,
                              child: Text(year),
                            ),
                          ),
                        ],
                        onChanged: (value) => setState(() {
                          _selectedYear = value;
                          _page = 1;
                        }),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildDateFilter(
                        value: _selectedMonth,
                        hint: 'All months',
                        options: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text('All months'),
                          ),
                          ...List.generate(
                            12,
                            (index) => DropdownMenuItem(
                              value: '${index + 1}',
                              child: Text(
                                Formatters.formatMonthYear(
                                  DateTime(2000, index + 1),
                                ).split(' ').first,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) => setState(() {
                          _selectedMonth = value;
                          _page = 1;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: KosMateFilterSortBar<PaymentModel>(
                  filterOptions: const ['All', 'Pending', 'Paid', 'Overdue'],
                  selectedFilter: _selectedFilter,
                  onFilterChanged: (f) => setState(() {
                    _selectedFilter = f;
                    _page = 1;
                  }),
                  sortOptions: sortOptions,
                  selectedSortId: _sortId,
                  onSortChanged: (s) => setState(() {
                    _sortId = s;
                    _page = 1;
                  }),
                  totalCount: filtered.length,
                  itemLabel: filtered.length == 1 ? 'invoice' : 'invoices',
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'No payment records found.',
                          style: TextStyle(color: AppTheme.textMuted),
                        ),
                      )
                    : Column(
                        children: [
                          Expanded(
                            child: ListView.builder(
                              controller: scrollCtrl,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 8,
                              ),
                              itemCount: entries.length,
                              itemBuilder: (ctx, idx) {
                                final entry = entries[idx];
                                if (entry.payment == null) {
                                  return Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      2,
                                      10,
                                      2,
                                      6,
                                    ),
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
                                          child: Divider(
                                            color: AppTheme.borderLight,
                                          ),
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
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Column(
                                    children: [
                                      InkWell(
                                        onTap: () => PaymentDetailSheet.show(
                                          context,
                                          p,
                                          onMarkPaid: !isPaid
                                              ? () => _markPaid(p)
                                              : null,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: AppTheme.borderLight,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              CircleAvatar(
                                                radius: 18,
                                                backgroundColor: isPaid
                                                    ? AppTheme.successLight
                                                    : AppTheme.destructiveLight,
                                                child: Icon(
                                                  isPaid
                                                      ? Icons.check
                                                      : Icons.receipt_outlined,
                                                  size: 16,
                                                  color: isPaid
                                                      ? AppTheme.successColor
                                                      : AppTheme
                                                            .destructiveColor,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      p.user?.name ?? 'Tenant',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                    Text(
                                                      'Room ${p.room?.roomNumber ?? p.roomId} • Due ${Formatters.formatDate(p.dueDate)}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color:
                                                            AppTheme.textMuted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    Formatters.formatCurrency(
                                                      p.amount,
                                                    ),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  if (!isPaid) ...[
                                                    const SizedBox(height: 4),
                                                    GestureDetector(
                                                      onTap: () => _markPaid(p),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 8,
                                                              vertical: 2,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: AppTheme
                                                              .accentColor,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                4,
                                                              ),
                                                        ),
                                                        child: const Text(
                                                          'Mark Paid',
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (canDelete)
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton.icon(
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
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          KosMatePaginationBar(
                            currentPage: paged.safePage,
                            totalPages: paged.totalPages,
                            totalItems: groupedPayments.length,
                            startIndex: paged.startIndex,
                            endIndex: paged.endIndex,
                            pageSize: _pageSize,
                            onPageChanged: (p) => setState(() => _page = p),
                            onPageSizeChanged: (s) => setState(() {
                              _pageSize = s;
                              _page = 1;
                            }),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  Widget _buildDateFilter({
    required String value,
    required String hint,
    required List<DropdownMenuItem<String>> options,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderMedium),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            size: 18,
            color: AppTheme.accentColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String>(
              value: value,
              hint: Text(hint),
              isExpanded: true,
              underline: const SizedBox.shrink(),
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 13,
                color: AppTheme.textDark,
              ),
              items: options,
              onChanged: (selected) {
                if (selected != null) onChanged(selected);
              },
            ),
          ),
        ],
      ),
    );
  }
}
