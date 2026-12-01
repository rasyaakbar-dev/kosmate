import 'package:flutter/material.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../core/widgets/zoomable_image.dart';
import '../../../models/booking_model.dart';
import '../../../models/complaint_model.dart';
import '../../../models/payment_model.dart';
import '../../../models/room_model.dart';
import '../../../models/user_model.dart';
import 'widgets/owner_complaints_sheet.dart';
import 'widgets/owner_payments_sheet.dart';
import 'widgets/tenant_inspector_sheet.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class OwnerManagementHubTab extends StatefulWidget {
  final UserModel user;

  const OwnerManagementHubTab({super.key, required this.user});

  @override
  State<OwnerManagementHubTab> createState() => _OwnerManagementHubTabState();
}

class _OwnerManagementHubTabState extends State<OwnerManagementHubTab> {
  final _houseService = sl.house;
  final _roomService = sl.room;
  final _paymentService = sl.payment;
  final _complaintService = sl.complaint;
  final _bookingService = sl.booking;
  final _searchController = TextEditingController();

  bool _isLoading = true;
  String _searchQuery = '';

  List<BookingModel> _occupiedBookings = [];
  List<BookingModel> _pendingBookings = [];
  List<PaymentModel> _allPayments = [];
  List<ComplaintModel> _allComplaints = [];

  Map<int, List<ComplaintModel>> _complaintsByTenant = {};
  Map<int, List<PaymentModel>> _paymentsByTenant = {};

  @override
  void initState() {
    super.initState();
    _loadManagementData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadManagementData() async {
    setState(() => _isLoading = true);
    try {
      final ownerId = widget.user.userId;

      final houses = await _houseService.getHousesByOwner(ownerId);

      final allRoom = <RoomModel>[];
      for (final h in houses) {
        final rooms = await _roomService.getRoom(houseId: h.houseId);
        allRoom.addAll(rooms);
      }

      final List<BookingModel> activeBookings = [];
      final List<BookingModel> pendingBookings = [];
      if (allRoom.isNotEmpty) {
        try {
          final roomIds = allRoom.map((r) => r.roomId).toList();
          final bookings = await _bookingService.getBookingsByRoomIds(roomIds);

          for (final b in bookings) {
            final matchedRoom = allRoom.where((r) => r.roomId == b.roomId);
            BookingModel fullBooking = b;
            if (matchedRoom.isNotEmpty) {
              final r = matchedRoom.first;
              final matchedHouse = houses.where((h) => h.houseId == r.houseId);
              final houseObj = matchedHouse.isNotEmpty
                  ? matchedHouse.first
                  : null;
              final fullRoom = r.copyWith(house: houseObj);
              fullBooking = b.copyWith(room: fullRoom);
            }

            if (b.status == BookingStatus.approved) {
              activeBookings.add(fullBooking);
            } else if (b.status == BookingStatus.pending) {
              pendingBookings.add(fullBooking);
            }
          }
        } catch (_) {}
      }
      _occupiedBookings = activeBookings;
      _pendingBookings = pendingBookings;

      final payments = await _paymentService.getPaymentsForOwner(ownerId);
      _allPayments = payments;
      final Map<int, List<PaymentModel>> paymentMap = {};
      for (final p in payments) {
        paymentMap.putIfAbsent(p.userId, () => []).add(p);
      }
      _paymentsByTenant = paymentMap;

      final complaints = await _complaintService.getComplaintsForOwner(ownerId);
      _allComplaints = complaints;
      final Map<int, List<ComplaintModel>> complaintMap = {};
      for (final c in complaints) {
        complaintMap.putIfAbsent(c.userId, () => []).add(c);
      }
      _complaintsByTenant = complaintMap;

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _approveBooking(BookingModel booking) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _bookingService.updateBookingStatus(
        bookingId: booking.bookingId,
        status: BookingStatus.approved,
      );

      messenger.showSnackBar(
        const SnackBar(
          content: Text('Pemesanan disetujui.'),
          backgroundColor: AppTheme.successColor,
        ),
      );
      _loadManagementData();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Gagal menyetujui pemesanan. ${userFacingError(e)}'),
          backgroundColor: AppTheme.destructiveColor,
        ),
      );
    }
  }

  Future<void> _rejectBooking(BookingModel booking) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tolak Permintaan Pemesanan'),
        content: Text(
          'Apakah Anda yakin ingin menolak permintaan pemesanan kamar ${booking.room?.roomNumber ?? booking.roomId} dari ${booking.user?.name ?? "penyewa"}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.destructiveColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tolak'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await _bookingService.updateBookingStatus(
          bookingId: booking.bookingId,
          status: BookingStatus.rejected,
        );
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Permintaan pemesanan ditolak.'),
            backgroundColor: AppTheme.warningColor,
          ),
        );
        _loadManagementData();
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Gagal menolak pemesanan. ${userFacingError(e)}'),
            backgroundColor: AppTheme.destructiveColor,
          ),
        );
      }
    }
  }

  void _showIssueInvoiceDialog({BookingModel? preselectedBooking}) {
    if (_occupiedBookings.isEmpty && preselectedBooking == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada penyewa aktif untuk dibuatkan tagihan.'),
          backgroundColor: AppTheme.warningColor,
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (_) => _IssueInvoiceDialog(
        bookings: _occupiedBookings,
        initialBooking: preselectedBooking ?? _occupiedBookings.first,
        onSubmit: (booking, amount, dueDate) async {
          await _paymentService.createPayment(
            userId: booking.userId,
            roomId: booking.roomId,
            amount: amount,
            dueDate: dueDate,
          );
          if (mounted) _loadManagementData();
        },
      ),
    );
  }

  void _openComplaintsManagement() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => OwnerComplaintsSheet(ownerId: widget.user.userId),
    ).then((_) {
      if (mounted) _loadManagementData();
    });
  }

  void _openPaymentsManagement() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => OwnerPaymentsSheet(
        payments: _allPayments,
        onPaymentUpdated: () {
          _loadManagementData();
        },
        onIssueInvoice: () {
          Navigator.pop(ctx);
          _showIssueInvoiceDialog();
        },
      ),
    );
  }

  void _openTenantInspector(BookingModel booking) {
    final tenant = booking.user;
    if (tenant == null) return;

    final tenantComplaints = _complaintsByTenant[tenant.userId] ?? [];
    final tenantPayments = _paymentsByTenant[tenant.userId] ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TenantInspectorSheet(
        booking: booking,
        complaints: tenantComplaints,
        payments: tenantPayments,
        onDataChanged: _loadManagementData,
        onIssueInvoice: () {
          Navigator.pop(ctx);
          _showIssueInvoiceDialog(preselectedBooking: booking);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final activeComplaintsCount = _allComplaints
        .where((c) => c.status != ComplaintStatus.resolved)
        .length;
    final unpaidPaymentsCount = _allPayments
        .where(
          (p) =>
              p.status == PaymentStatus.pending ||
              p.status == PaymentStatus.overdue,
        )
        .length;

    final filteredBookings = _occupiedBookings.where((b) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final nameMatch = b.user?.name.toLowerCase().contains(q) ?? false;
      final phoneMatch = b.user?.phone.toLowerCase().contains(q) ?? false;
      final roomMatch =
          b.room?.roomNumber.toLowerCase().contains(q) ??
          b.roomId.toString().contains(q);
      final houseMatch =
          b.room?.house?.houseName.toLowerCase().contains(q) ?? false;
      return nameMatch || phoneMatch || roomMatch || houseMatch;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadManagementData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildOverviewCard(
                    title: 'Lihat semua\nkeluhan',
                    countText: '${_allComplaints.length} total',
                    badgeText: activeComplaintsCount > 0
                        ? '$activeComplaintsCount terbuka'
                        : 'Semua Selesai',
                    badgeColor: activeComplaintsCount > 0
                        ? AppTheme.warningLight
                        : AppTheme.successLight,
                    badgeTextColor: activeComplaintsCount > 0
                        ? AppTheme.warningColor
                        : AppTheme.successColor,
                    icon: Icons.build_circle_outlined,
                    onTap: _openComplaintsManagement,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildOverviewCard(
                    title: 'Lihat semua\npembayaran',
                    countText: '${_allPayments.length} tagihan',
                    badgeText: unpaidPaymentsCount > 0
                        ? '$unpaidPaymentsCount belum lunas'
                        : 'Terbaru',
                    badgeColor: unpaidPaymentsCount > 0
                        ? AppTheme.destructiveLight
                        : AppTheme.successLight,
                    badgeTextColor: unpaidPaymentsCount > 0
                        ? AppTheme.destructiveColor
                        : AppTheme.successColor,
                    icon: Icons.receipt_long_outlined,
                    onTap: _openPaymentsManagement,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            if (_pendingBookings.isNotEmpty) ...[
              _buildPendingBookingsSection(),
              const SizedBox(height: 24),
            ],

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Penyewa Aktif',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.foregroundColor,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_occupiedBookings.length} aktif',
                    style: const TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari nama penyewa, kamar, atau rumah kos...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppTheme.textMuted,
                  size: 20,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.clear,
                          size: 18,
                          color: AppTheme.destructiveColor,
                        ),
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 14,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.borderMedium),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.borderMedium),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: AppTheme.accentColor,
                    width: 1.5,
                  ),
                ),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
            const SizedBox(height: 16),

            if (_occupiedBookings.isEmpty)
              _buildEmptyTenantsState()
            else if (filteredBookings.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'Tidak ada penyewa yang cocok dengan pencarian Anda.',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredBookings.length,
                itemBuilder: (context, idx) {
                  final booking = filteredBookings[idx];
                  final tenant = booking.user;
                  final tenantId = tenant?.userId ?? 0;
                  final openComplaints = (_complaintsByTenant[tenantId] ?? [])
                      .where((c) => c.status != ComplaintStatus.resolved)
                      .length;
                  final hasUnpaid = (_paymentsByTenant[tenantId] ?? []).any(
                    (p) =>
                        p.status == PaymentStatus.pending ||
                        p.status == PaymentStatus.overdue,
                  );

                  return _buildTenantCard(
                    booking: booking,
                    openComplaintsCount: openComplaints,
                    hasUnpaidPayment: hasUnpaid,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingBookingsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Permintaan Pemesanan Menunggu',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.foregroundColor,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.warningLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_pendingBookings.length} Aksi Dibutuhkan',
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.warningColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._pendingBookings.map((b) => _buildPendingBookingCard(b)),
      ],
    );
  }

  Widget _buildPendingBookingCard(BookingModel b) {
    final tenant = b.user;
    final room = b.room;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.warningLight, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ZoomableImage(
                imageProvider:
                    tenant?.avatarUrl != null && tenant!.avatarUrl!.isNotEmpty
                    ? NetworkImage(tenant.avatarUrl!)
                    : null,
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: AppTheme.warningLight,
                  backgroundImage:
                      tenant?.avatarUrl != null && tenant!.avatarUrl!.isNotEmpty
                      ? NetworkImage(tenant.avatarUrl!)
                      : null,
                  child: tenant?.avatarUrl == null || tenant!.avatarUrl!.isEmpty
                      ? Text(
                          tenant?.name.isNotEmpty == true
                              ? tenant!.name[0].toUpperCase()
                              : 'T',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.warningColor,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tenant?.name ?? 'Permintaan Penyewa',
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.foregroundColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${room?.house?.houseName ?? "Rumah Kos"} • ${room?.roomNumber ?? "Kamar ${b.roomId}"}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (room?.price != null)
                Text(
                  '${Formatters.formatCurrency(room!.price)}/bulan',
                  style: const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.surfaceLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: AppTheme.accentColor,
                ),
                const SizedBox(width: 6),
                Text(
                  'Mulai sewa yang diinginkan: ${Formatters.formatDate(b.requestDate)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (b.notes != null && b.notes!.trim().isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '• Note: ${b.notes!.trim()}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => _rejectBooking(b),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.destructiveColor,
                  side: const BorderSide(color: AppTheme.destructiveColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Tolak'),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: () => _approveBooking(b),
                icon: const Icon(Icons.check, size: 16),
                label: const Text('Setujui & Terbitkan Tagihan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCard({
    required String title,
    required String countText,
    required String badgeText,
    required Color badgeColor,
    required Color badgeTextColor,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.iconBadgeBackground,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: AppTheme.accentColor, size: 20),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: AppTheme.textSubtle,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.foregroundColor,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                countText,
                style: const TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 12,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: badgeTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTenantCard({
    required BookingModel booking,
    required int openComplaintsCount,
    required bool hasUnpaidPayment,
  }) {
    final tenant = booking.user;
    final tenantName = tenant?.name ?? 'Penyewa';
    final avatarUrl = tenant?.avatarUrl?.trim();
    final room = booking.room;
    final roomNumber = room?.roomNumber ?? 'Kamar ${booking.roomId}';
    final houseName = room?.house?.houseName ?? 'Rumah Kos';
    final phone = tenant?.phone ?? 'Nomor telepon belum tersedia';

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
          onTap: () => _openTenantInspector(booking),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              children: [
                ZoomableImage(
                  imageProvider: avatarUrl?.isNotEmpty == true
                      ? NetworkImage(avatarUrl!)
                      : null,
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: AppTheme.primaryLight,
                    backgroundImage: avatarUrl?.isNotEmpty == true
                        ? NetworkImage(avatarUrl!)
                        : null,
                    child: avatarUrl?.isNotEmpty == true
                        ? null
                        : Text(
                            tenantName.isNotEmpty
                                ? tenantName[0].toUpperCase()
                                : 'T',
                            style: const TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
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
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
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
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 110),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                roomNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        houseName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.phone_outlined,
                            size: 13,
                            color: AppTheme.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              phone,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textDark,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (openComplaintsCount > 0 || hasUnpaidPayment) ...[
                            const SizedBox(width: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (openComplaintsCount > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.warningLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '$openComplaintsCount keluhan',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.warningColor,
                                      ),
                                    ),
                                  ),
                                if (hasUnpaidPayment)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.destructiveLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'Pembayaran Jatuh Tempo',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.destructiveColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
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

  Widget _buildEmptyTenantsState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40.0, horizontal: 20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.people_outline_rounded,
                size: 44,
                color: AppTheme.accentColor,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum Ada Penyewa Aktif',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.foregroundColor,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Saat penyewa memesan dan menempati kamar, informasi, keluhan, dan tagihannya akan ditampilkan di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _IssueInvoiceDialog extends StatefulWidget {
  final List<BookingModel> bookings;
  final BookingModel initialBooking;
  final Future<void> Function(
    BookingModel booking,
    double amount,
    DateTime dueDate,
  )
  onSubmit;

  const _IssueInvoiceDialog({
    required this.bookings,
    required this.initialBooking,
    required this.onSubmit,
  });

  @override
  State<_IssueInvoiceDialog> createState() => _IssueInvoiceDialogState();
}

class _IssueInvoiceDialogState extends State<_IssueInvoiceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late BookingModel _selectedBooking;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedBooking = widget.initialBooking;
    _amountController = TextEditingController(
      text: _selectedBooking.room?.price.toInt().toString() ?? '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSubmitting = true);
    try {
      await widget.onSubmit(
        _selectedBooking,
        double.parse(_amountController.text.trim()),
        _dueDate,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Tagihan berhasil diterbitkan.'),
          backgroundColor: AppTheme.successColor,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Terjadi kesalahan: ${userFacingError(error)}'),
          backgroundColor: AppTheme.destructiveColor,
        ),
      );
    }
  }

  Future<void> _selectDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text(
        'Terbitkan Tagihan untuk Penyewa',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih Penyewa / Kamar',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<BookingModel>(
                isExpanded: true,
                initialValue: _selectedBooking,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: widget.bookings.map((booking) {
                  final name = booking.user?.name ?? 'Penyewa';
                  final room =
                      booking.room?.roomNumber ?? 'Kamar ${booking.roomId}';
                  return DropdownMenuItem(
                    value: booking,
                    child: Text(
                      '$name • $room',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: _isSubmitting
                    ? null
                    : (booking) {
                        if (booking == null) return;
                        setState(() {
                          _selectedBooking = booking;
                          _amountController.text =
                              booking.room?.price.toInt().toString() ?? '';
                        });
                      },
              ),
              const SizedBox(height: 14),
              const Text(
                'Jumlah Tagihan (Rp) *',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _amountController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Silakan masukkan jumlah';
                  }
                  final amount = double.tryParse(value.trim());
                  if (amount == null || amount <= 0) {
                    return 'Masukkan jumlah yang valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              const Text(
                'Tanggal Jatuh Tempo *',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: _isSubmitting ? null : _selectDueDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.borderMedium),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(Formatters.formatDate(_dueDate)),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: AppTheme.accentColor,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        KosMateCancelButton(
          isOutlined: false,
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.accentColor,
            foregroundColor: Colors.white,
          ),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Terbitkan Tagihan'),
        ),
      ],
    );
  }
}
