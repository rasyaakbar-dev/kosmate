import 'package:flutter/material.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/complaint_response_sheet.dart';
import '../../../core/widgets/kosmate_app_bar.dart';
import '../../../core/widgets/payment_detail_sheet.dart';
import '../../../core/widgets/zoomable_image.dart';
import '../../../models/booking_model.dart';
import '../../../models/complaint_model.dart';
import '../../../models/house_model.dart';
import '../../../models/payment_model.dart';
import '../../../models/room_model.dart';
import '../../../models/user_model.dart';
import '../../houses/house_detail_screen.dart';
import '../../owner/rooms/room_detail_screen.dart';
import '../payments/admin_payment_form_screen.dart';
import 'admin_user_form_screen.dart';
import 'widgets/user_detail_tiles.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final UserModel user;
  final UserModel? currentUser;

  const AdminUserDetailScreen({
    super.key,
    required this.user,
    this.currentUser,
  });

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  final _bookingService = sl.booking;
  final _paymentService = sl.payment;
  final _complaintService = sl.complaint;
  final _houseService = sl.house;
  final _roomService = sl.room;
  final _userService = sl.user;

  late UserModel _user;
  List<BookingModel> _bookings = [];
  List<PaymentModel> _payments = [];
  List<ComplaintModel> _complaints = [];
  List<HouseModel> _houses = [];
  Map<int, List<RoomModel>> _houseRoom = {};
  final Set<int> _cancellingBookingIds = {};

  bool _isLoading = true;

  UserModel get _viewer =>
      widget.currentUser ??
      UserModel(
        userId: 0,
        name: 'Administrator',
        email: '',
        phone: '',
        role: UserRole.admin,
        createdAt: DateTime.now(),
      );

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    setState(() => _isLoading = true);
    try {
      final refreshedUser = await _userService.getUserById(_user.userId);
      if (refreshedUser != null) _user = refreshedUser;

      List<BookingModel> bookings = [];
      List<PaymentModel> payments = [];
      List<ComplaintModel> complaints = [];
      List<HouseModel> houses = [];
      final Map<int, List<RoomModel>> houseRoom = {};

      if (_user.role == UserRole.owner) {
        houses = await _houseService.getHousesByOwner(_user.userId);
        for (final h in houses) {
          houseRoom[h.houseId] = await _roomService.getRoom(houseId: h.houseId);
        }
      } else if (_user.role == UserRole.tenant) {
        bookings = await _bookingService.getBookingsByUser(_user.userId);
        payments = await _paymentService.getPaymentsByUser(_user.userId);
        complaints = await _complaintService.getComplaintsByUser(_user.userId);
      }

      if (mounted) {
        setState(() {
          _bookings = bookings;
          _payments = payments;
          _complaints = complaints;
          _houses = houses;
          _houseRoom = houseRoom;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openEditUser() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AdminUserFormScreen(user: _user)),
    );
    if (updated == true && mounted) {
      _loadUserData();
    }
  }

  Future<void> _forceCancelBooking(BookingModel booking) async {
    if (widget.currentUser?.role != UserRole.admin ||
        (booking.status != BookingStatus.pending &&
            booking.status != BookingStatus.approved) ||
        _cancellingBookingIds.contains(booking.bookingId)) {
      return;
    }

    final roomName = booking.room?.roomNumber ?? '${booking.roomId}';
    final houseName = booking.room?.house?.houseName ?? 'Rumah Kos';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan Pemesanan Secara Paksa?'),
        content: Text(
          "Batalkan pemesanan ${booking.user?.name ?? 'penyewa ini'} untuk kamar $roomName di $houseName? "
          'Tindakan ini melewati batasan pembatalan penyewa dan tidak dapat dibatalkan.'
          '${booking.status == BookingStatus.approved ? '\n\nKamar akan kembali tersedia.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Pertahankan Pemesanan'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.cancel_outlined, size: 18),
            label: const Text('Batalkan Paksa'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.destructiveColor,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancellingBookingIds.add(booking.bookingId));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _bookingService.forceCancelBooking(bookingId: booking.bookingId);
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Pemesanan berhasil dibatalkan secara paksa.'),
          backgroundColor: AppTheme.successColor,
        ),
      );
      await _loadUserData();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Gagal membatalkan pemesanan secara paksa. ${userFacingError(error)}',
          ),
          backgroundColor: AppTheme.destructiveColor,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _cancellingBookingIds.remove(booking.bookingId));
      }
    }
  }

  Future<void> _openPaymentForm([PaymentModel? payment]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminPaymentFormScreen(
          payment: payment,
          initialUserId: payment == null ? _user.userId : null,
        ),
      ),
    );
    if (changed == true && mounted) {
      _loadUserData();
    }
  }

  Future<void> _openHouseDetail(HouseModel house) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => HouseDetailScreen(house: house, currentUser: _viewer),
      ),
    );
    if (changed == true && mounted) {
      _loadUserData();
    }
  }

  Future<void> _openRoomDetail(RoomModel room) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomDetailScreen(room: room, currentUser: _viewer),
      ),
    );
    if (mounted) {
      _loadUserData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleBookings = _bookings
        .where(
          (booking) =>
              booking.status == BookingStatus.approved ||
              booking.status == BookingStatus.pending,
        )
        .toList();

    ImageProvider? avatarImage;
    if (_user.avatarUrl != null && _user.avatarUrl!.isNotEmpty) {
      avatarImage = NetworkImage(_user.avatarUrl!);
    }

    return Scaffold(
      appBar: KosMateAppBar(title: _user.name, showBackButton: true),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadUserData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderLight),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              ZoomableImage(
                                imageProvider: avatarImage,
                                child: CircleAvatar(
                                  radius: 32,
                                  backgroundColor: AppTheme.primaryLight,
                                  backgroundImage: avatarImage,
                                  child: avatarImage == null
                                      ? Text(
                                          _user.name.isNotEmpty
                                              ? _user.name[0].toUpperCase()
                                              : 'U',
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.primaryColor,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _user.name,
                                            style: const TextStyle(
                                              fontFamily: 'Roboto',
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.foregroundColor,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        UserRoleBadge(role: _user.role),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _user.email,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                    if (_user.phone.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        _user.phone,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSubtle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _openEditUser,
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Ubah Pengguna & Foto'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.primaryColor,
                                side: const BorderSide(
                                  color: AppTheme.primaryColor,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (_user.role == UserRole.owner) ...[
                      UserDetailSectionHeader(
                        title: 'Rumah Kos yang Dikelola',
                        count: '${_houses.length}',
                        icon: Icons.apartment_outlined,
                      ),
                      const SizedBox(height: 10),
                      if (_houses.isEmpty)
                        const UserDetailEmptyTile(
                          text: 'Pemilik ini belum memiliki rumah kos.',
                        )
                      else
                        ..._houses.map(
                          (h) => UserDetailHouseTile(
                            house: h,
                            rooms: _houseRoom[h.houseId] ?? [],
                            onTap: () => _openHouseDetail(h),
                          ),
                        ),
                      const SizedBox(height: 22),
                      Builder(
                        builder: (context) {
                          final allRoom =
                              <({HouseModel house, RoomModel room})>[];
                          for (final h in _houses) {
                            final rooms = _houseRoom[h.houseId] ?? [];
                            for (final r in rooms) {
                              allRoom.add((house: h, room: r));
                            }
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              UserDetailSectionHeader(
                                title: 'Kamar yang Dikelola',
                                count: '${allRoom.length}',
                                icon: Icons.meeting_room_outlined,
                              ),
                              const SizedBox(height: 10),
                              if (allRoom.isEmpty)
                                const UserDetailEmptyTile(
                                  text: 'Belum ada kamar yang ditambahkan ke rumah kos ini.',
                                )
                              else
                                ...allRoom.map(
                                  (entry) => UserDetailOwnerRoomTile(
                                    room: entry.room,
                                    house: entry.house,
                                    onTap: () => _openRoomDetail(
                                      entry.room.copyWith(house: entry.house),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ] else if (_user.role == UserRole.tenant) ...[
                      UserDetailSectionHeader(
                        title: 'Kamar Aktif & Permintaan Pemesanan',
                        count: '${visibleBookings.length}',
                        icon: Icons.meeting_room_outlined,
                      ),
                      const SizedBox(height: 10),
                      if (visibleBookings.isEmpty)
                        const UserDetailEmptyTile(
                          text: 'Tidak ada kamar yang ditempati atau permintaan pemesanan yang menunggu.',
                        )
                      else
                        ...visibleBookings.map(
                          (b) => UserDetailBookingTile(
                            booking: b,
                            onTap: b.room != null
                                ? () => _openRoomDetail(b.room!)
                                : null,
                            onForceCancel:
                                widget.currentUser?.role == UserRole.admin &&
                                    (b.status == BookingStatus.pending ||
                                        b.status == BookingStatus.approved)
                                ? () => _forceCancelBooking(b)
                                : null,
                            isCancelling: _cancellingBookingIds.contains(
                              b.bookingId,
                            ),
                          ),
                        ),
                      const SizedBox(height: 22),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: UserDetailSectionHeader(
                              title: 'Pembayaran & Tagihan',
                              count: '${_payments.length}',
                              icon: Icons.receipt_long_outlined,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _openPaymentForm(),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Tagihan Baru'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.accentColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_payments.isEmpty)
                        const UserDetailEmptyTile(
                          text: 'Belum ada data pembayaran atau tagihan.',
                        )
                      else
                        ..._payments.map(
                          (p) => UserDetailPaymentTile(
                            payment: p,
                            onTap: () => PaymentDetailSheet.show(
                              context,
                              p,
                              onEdit: () => _openPaymentForm(p),
                            ),
                          ),
                        ),
                      const SizedBox(height: 22),

                      UserDetailSectionHeader(
                        title: 'Keluhan',
                        count: '${_complaints.length}',
                        icon: Icons.feedback_outlined,
                      ),
                      const SizedBox(height: 10),
                      if (_complaints.isEmpty)
                        const UserDetailEmptyTile(
                          text: 'Belum ada keluhan yang diajukan.',
                        )
                      else
                        ..._complaints.map(
                          (c) => UserDetailComplaintTile(
                            complaint: c,
                            onTap: () => ComplaintResponseSheet.show(
                              context,
                              c,
                              onUpdated: _loadUserData,
                            ),
                          ),
                        ),
                    ] else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.admin_panel_settings_outlined,
                              color: AppTheme.primaryColor,
                              size: 24,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Akun administrator sistem dengan akses penuh untuk mengelola platform.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }
}
