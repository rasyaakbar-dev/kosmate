import 'package:flutter/material.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/kosmate_app_bar.dart';
import '../../../core/widgets/list_controls.dart';
import '../../../core/widgets/payment_detail_sheet.dart';
import '../../../models/payment_model.dart';
import 'admin_payment_form_screen.dart';

class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  final _paymentService = sl.payment;
  final _searchController = TextEditingController();

  List<PaymentModel> _allPayments = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _selectedStatusFilter = 'All';
  String _sortId = 'due_desc';
  int _page = 1;
  int _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _loadPayments();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPayments() async {
    setState(() => _isLoading = true);
    try {
      final payments = await _paymentService.getAllPayments();
      if (mounted) {
        setState(() {
          _allPayments = payments;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openPaymentForm([PaymentModel? payment]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminPaymentFormScreen(payment: payment),
      ),
    );
    if (changed == true && mounted) {
      _loadPayments();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sortOptions = [
      KosMateSortOption<PaymentModel>(
        id: 'due_desc',
        label: 'Jatuh Tempo (Terbaru)',
        comparator: (a, b) => b.dueDate.compareTo(a.dueDate),
      ),
      KosMateSortOption<PaymentModel>(
        id: 'due_asc',
        label: 'Jatuh Tempo (Terlama)',
        comparator: (a, b) => a.dueDate.compareTo(b.dueDate),
      ),
      KosMateSortOption<PaymentModel>(
        id: 'amount_desc',
        label: 'Jumlah: Terbesar ke Terkecil',
        comparator: (a, b) => b.amount.compareTo(a.amount),
      ),
      KosMateSortOption<PaymentModel>(
        id: 'amount_asc',
        label: 'Jumlah: Terkecil ke Terbesar',
        comparator: (a, b) => a.amount.compareTo(b.amount),
      ),
      KosMateSortOption<PaymentModel>(
        id: 'tenant_asc',
        label: 'Penyewa (A–Z)',
        comparator: (a, b) => (a.user?.name ?? '').toLowerCase().compareTo(
          (b.user?.name ?? '').toLowerCase(),
        ),
      ),
    ];

    final filtered = _allPayments.where((p) {
      if (_selectedStatusFilter != 'All') {
        if (_selectedStatusFilter == 'Menunggu' &&
            p.status != PaymentStatus.pending) {
          return false;
        }
        if (_selectedStatusFilter == 'Lunas' &&
            p.status != PaymentStatus.paid) {
          return false;
        }
        if (_selectedStatusFilter == 'Terlambat' &&
            p.status != PaymentStatus.overdue) {
          return false;
        }
        if (_selectedStatusFilter == 'Dibatalkan' &&
            p.status != PaymentStatus.cancelled) {
          return false;
        }
      }

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final tenant = p.user?.name.toLowerCase() ?? '';
        final room = p.room?.roomNumber.toLowerCase() ?? '';
        final house = p.room?.house?.houseName.toLowerCase() ?? '';
        return tenant.contains(q) || room.contains(q) || house.contains(q);
      }
      return true;
    }).toList();

    final selectedSort = sortOptions.firstWhere(
      (s) => s.id == _sortId,
      orElse: () => sortOptions.first,
    );
    filtered.sort(selectedSort.comparator);

    final paged = paginateList(filtered, _page, _pageSize);

    final totalCount = _allPayments.length;
    final pendingCount = _allPayments
        .where((p) => p.status == PaymentStatus.pending)
        .length;
    final overdueCount = _allPayments
        .where((p) => p.status == PaymentStatus.overdue)
        .length;
    final paidCount = _allPayments
        .where((p) => p.status == PaymentStatus.paid)
        .length;

    return Scaffold(
      appBar: const KosMateAppBar(
        title: 'Pembayaran Platform',
        showBackButton: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPaymentForm(),
        backgroundColor: AppTheme.accentColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tagihan Baru'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPayments,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Semua Tagihan & Pembayaran',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.foregroundColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Ringkasan seluruh transaksi penyewa di semua rumah kos',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 13,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 16),

                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceLight,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildStatColumn(
                                  'Total',
                                  '$totalCount',
                                  AppTheme.primaryColor,
                                ),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: AppTheme.borderMedium,
                                ),
                                _buildStatColumn(
                                  'Lunas',
                                  '$paidCount',
                                  AppTheme.successColor,
                                ),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: AppTheme.borderMedium,
                                ),
                                _buildStatColumn(
                                  'Menunggu',
                                  '$pendingCount',
                                  AppTheme.warningColor,
                                ),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: AppTheme.borderMedium,
                                ),
                                _buildStatColumn(
                                  'Terlambat',
                                  '$overdueCount',
                                  AppTheme.destructiveColor,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          KosMateSearchField(
                            controller: _searchController,
                            hintText: 'Cari penyewa, kamar, atau rumah kos...',
                            onChanged: (val) => setState(() {
                              _searchQuery = val.trim();
                              _page = 1;
                            }),
                          ),
                          const SizedBox(height: 10),

                          KosMateFilterSortBar<PaymentModel>(
                            filterOptions: const [
                              'All',
                              'Menunggu',
                              'Lunas',
                              'Terlambat',
                              'Dibatalkan',
                            ],
                            selectedFilter: _selectedStatusFilter,
                            onFilterChanged: (f) => setState(() {
                              _selectedStatusFilter = f;
                              _page = 1;
                            }),
                            sortOptions: sortOptions,
                            selectedSortId: _sortId,
                            onSortChanged: (s) => setState(() {
                              _sortId = s;
                              _page = 1;
                            }),
                            totalCount: filtered.length,
                            itemLabel: 'tagihan',
                          ),
                          const SizedBox(height: 14),

                          if (filtered.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: Text(
                                  'Data pembayaran tidak ditemukan.',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            )
                          else ...[
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: paged.pageItems.length,
                              itemBuilder: (context, idx) {
                                final p = paged.pageItems[idx];
                                return _buildPaymentTile(p);
                              },
                            ),
                          ],
                          const SizedBox(height: 60),
                        ],
                      ),
                    ),
                  ),
                  if (filtered.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: KosMatePaginationBar(
                        currentPage: paged.safePage,
                        totalPages: paged.totalPages,
                        totalItems: filtered.length,
                        startIndex: paged.startIndex,
                        endIndex: paged.endIndex,
                        pageSize: _pageSize,
                        onPageChanged: (p) => setState(() => _page = p),
                        onPageSizeChanged: (s) => setState(() {
                          _pageSize = s;
                          _page = 1;
                        }),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 11,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentTile(PaymentModel p) {
    Color badgeBg;
    Color badgeText;
    switch (p.status) {
      case PaymentStatus.paid:
        badgeBg = AppTheme.successLight;
        badgeText = AppTheme.successColor;
        break;
      case PaymentStatus.pending:
        badgeBg = AppTheme.warningLight;
        badgeText = AppTheme.warningColor;
        break;
      case PaymentStatus.overdue:
        badgeBg = AppTheme.destructiveLight;
        badgeText = AppTheme.destructiveColor;
        break;
      case PaymentStatus.cancelled:
        badgeBg = AppTheme.surfaceLight;
        badgeText = AppTheme.textMuted;
        break;
    }

    final tenantName = p.user?.name ?? 'Pengguna #${p.userId}';
    final roomNumber = p.room?.roomNumber ?? 'Kamar #${p.roomId}';
    final houseName = p.room?.house?.houseName ?? 'Rumah Kos';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => PaymentDetailSheet.show(
            context,
            p,
            onEdit: () => _openPaymentForm(p),
          ),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.iconBadgeBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppTheme.accentColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              tenantName,
                              style: const TextStyle(
                                fontFamily: 'Roboto',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.foregroundColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              p.status.displayName,
                              style: TextStyle(
                                fontFamily: 'Roboto',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: badgeText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Kamar $roomNumber • $houseName',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            Formatters.formatCurrency(p.amount),
                            style: const TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          Text(
                            'Jatuh tempo: ${Formatters.formatDate(p.dueDate)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right,
                  color: AppTheme.textSubtle,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
