import 'package:flutter/material.dart';

import '../../../core/constants/room_types.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/complaint_response_sheet.dart';
import '../../../core/widgets/kosmate_app_bar.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../core/widgets/room_facilities_card.dart';
import '../../../models/booking_model.dart';
import '../../../models/complaint_model.dart';
import '../../../models/payment_model.dart';
import '../../../models/room_model.dart';
import '../../../models/user_model.dart';
import '../../admin/rooms/admin_room_form_screen.dart';
import 'room_form_screen.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class RoomDetailScreen extends StatefulWidget {
  final RoomModel room;
  final UserModel currentUser;

  const RoomDetailScreen({
    super.key,
    required this.room,
    required this.currentUser,
  });

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  final _roomService = sl.room;
  late RoomModel _room;
  bool _isLoading = true;

  BookingModel? _activeBooking;
  PaymentModel? _currentPayment;
  List<ComplaintModel> _roomComplaints = [];

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _loadRoomDetails();
  }

  Future<void> _loadRoomDetails() async {
    try {
      final updatedRoom = await _roomService.getRoomById(_room.roomId);
      if (updatedRoom != null && mounted) {
        _room = updatedRoom;
      }

      try {
        final activeBooking = await sl.booking.getLatestApprovedBookingForRoom(
          _room.roomId,
        );
        if (activeBooking != null && mounted) {
          _activeBooking = activeBooking;
        }
      } catch (_) {}

      try {
        final latestPayment = await sl.payment.getLatestPaymentForRoom(
          _room.roomId,
        );
        if (latestPayment != null && mounted) {
          _currentPayment = latestPayment;
        }
      } catch (_) {}

      try {
        final roomComplaints = await sl.complaint.getComplaintsByRoom(
          _room.roomId,
        );
        if (mounted) {
          _roomComplaints = roomComplaints;
        }
      } catch (_) {}

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showComplaintResponseDialog(ComplaintModel complaint) {
    ComplaintResponseSheet.show(
      context,
      complaint,
      onUpdated: () {
        setState(() => _isLoading = true);
        _loadRoomDetails();
      },
    );
  }

  Future<void> _deleteRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Kamar'),
        content: Text(
          'Apakah Anda yakin ingin menghapus kamar ${_room.roomNumber}?',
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await _roomService.deleteRoom(_room.roomId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kamar berhasil dihapus.'),
              backgroundColor: AppTheme.successColor,
            ),
          );
          Navigator.pop(context, true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menghapus kamar. ${userFacingError(e)}'),
              backgroundColor: AppTheme.destructiveColor,
            ),
          );
        }
      }
    }
  }

  Future<void> _editRoom() async {
    if (widget.currentUser.role == UserRole.admin) {
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => AdminRoomFormScreen(room: _room)),
      );
      if (changed == true && mounted) {
        setState(() => _isLoading = true);
        _loadRoomDetails();
      }
      return;
    }

    final updated = await Navigator.push<RoomModel>(
      context,
      MaterialPageRoute(
        builder: (_) => RoomFormScreen(
          room: _room,
          houseId: _room.houseId,
          ownerId: widget.currentUser.userId,
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _room = updated;
        _isLoading = true;
      });
      _loadRoomDetails();
    }
  }

  @override
  Widget build(BuildContext context) {
    final houseName = _room.house?.houseName ?? 'Rumah Kos';
    final floorLabel = _room.roomType.isNotEmpty
        ? RoomTypes.displayName(_room.roomType)
        : 'Lantai 1';

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackground,
      appBar: KosMateAppBar(
        title: 'Detail kamar',
        showBackButton: true,
        showLogo: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                builder: (ctx) => SafeArea(
                  child: Wrap(
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.edit_outlined,
                          color: AppTheme.primaryColor,
                        ),
                        title: const Text('Ubah Kamar'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _editRoom();
                        },
                      ),
                      ListTile(
                        leading: const Icon(
                          Icons.delete_outline,
                          color: AppTheme.destructiveColor,
                        ),
                        title: const Text(
                          'Hapus Kamar',
                          style: TextStyle(color: AppTheme.destructiveColor),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _deleteRoom();
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadRoomDetails,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 20.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppTheme.iconBadgeBackground,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.meeting_room_outlined,
                            color: AppTheme.accentColor,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _room.roomNumber,
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '$houseName • $floorLabel',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        KosMateStatusChip.fromRoomStatus(_room.status),
                      ],
                    ),
                    const SizedBox(height: 24),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.borderLight,
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Information',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildInfoRow(
                            'Renter',
                            _activeBooking?.user?.name ??
                                (_room.status == RoomStatus.occupied
                                    ? 'Terisi (Belum Ditetapkan)'
                                    : '-'),
                            isBold: true,
                          ),
                          const SizedBox(height: 14),
                          _buildInfoRow(
                            'Sewa bulanan',
                            Formatters.formatCurrency(_room.price),
                            isBold: true,
                          ),
                          const SizedBox(height: 14),
                          _buildInfoRow(
                            'Check-in',
                            _activeBooking != null
                                ? Formatters.formatDate(
                                    _activeBooking!.requestDate,
                                  )
                                : '-',
                            isBold: true,
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Fasilitas',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 8),
                          RoomFacilitiesCard(facilities: _room.facilities),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.warningLight,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.borderColor.withValues(alpha: 0.3),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Status saat ini',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _currentPayment != null
                                            ? Formatters.formatMonthYear(
                                                _currentPayment!.dueDate,
                                              )
                                            : 'Tagihan Saat Ini',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textDark,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _currentPayment != null
                                            ? 'Jatuh tempo ${Formatters.formatShortDate(_currentPayment!.dueDate)}'
                                            : 'Belum ada tagihan aktif',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_currentPayment != null)
                                  KosMateStatusChip.fromPaymentStatus(
                                    _currentPayment!.status,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.borderLight,
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Perbaikan & Keluhan',
                            style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (_roomComplaints.isEmpty)
                            const Row(
                              children: [
                                Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 18,
                                  color: AppTheme.successColor,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Belum ada laporan perbaikan untuk kamar ini',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.successColor,
                                  ),
                                ),
                              ],
                            )
                          else
                            ...List.generate(_roomComplaints.length, (i) {
                              final c = _roomComplaints[i];
                              return Padding(
                                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                                child: InkWell(
                                  onTap: () => _showComplaintResponseDialog(c),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceLight,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppTheme.borderLight,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.build_outlined,
                                          size: 18,
                                          color: AppTheme.accentColor,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            c.title,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.textDark,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        KosMateStatusChip.fromComplaintStatus(
                                          c.status,
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: AppTheme.accentColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),

                    const SizedBox(height: 36),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _deleteRoom,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.destructiveColor,
                              side: const BorderSide(
                                color: AppTheme.destructiveColor,
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text(
                              'Hapus',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _editRoom,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text(
                              'Ubah kamar',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isBold = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppTheme.textMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
              color: AppTheme.textDark,
            ),
          ),
        ),
      ],
    );
  }
}
