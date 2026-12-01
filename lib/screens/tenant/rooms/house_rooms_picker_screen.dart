import 'package:flutter/material.dart';

import '../../../core/constants/room_types.dart';
import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/kosmate_app_bar.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../core/widgets/list_controls.dart';
import '../../../core/widgets/owner_information_card.dart';
import '../../../core/widgets/room_facilities_card.dart';
import '../../../core/widgets/zoomable_image.dart';
import '../../../models/house_model.dart';
import '../../../models/room_model.dart';
import '../../../models/user_model.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class HouseRoomPickerScreen extends StatefulWidget {
  final HouseModel house;
  final UserModel user;
  final int? initialRoomId;

  const HouseRoomPickerScreen({
    super.key,
    required this.house,
    required this.user,
    this.initialRoomId,
  });

  @override
  State<HouseRoomPickerScreen> createState() => _HouseRoomPickerScreenState();
}

class _HouseRoomPickerScreenState extends State<HouseRoomPickerScreen> {
  final _roomService = sl.room;
  final _bookingService = sl.booking;

  final _searchController = TextEditingController();
  late Future<List<RoomModel>> _roomsFuture;
  bool _isSubmitting = false;
  bool _didOpenInitialRoom = false;
  String _searchQuery = '';
  String _selectedTypeFilter = 'All';
  String _sortId = 'price_asc';
  int _page = 1;
  int _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadRoom() {
    setState(() {
      _roomsFuture = _roomService.getRoom(
        houseId: widget.house.houseId,
        status: RoomStatus.available,
      );
    });
  }

  void _showRoomDetails(RoomModel room) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.9,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderMedium,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: 210,
                        width: double.infinity,
                        child: room.imageUrls.isEmpty
                            ? Container(
                                color: AppTheme.primaryLight,
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.meeting_room_outlined,
                                  size: 56,
                                  color: AppTheme.accentColor,
                                ),
                              )
                            : PageView.builder(
                                itemCount: room.imageUrls.length,
                                itemBuilder: (context, index) {
                                  final imageUrl = room.imageUrls[index];
                                  return ZoomableImage(
                                    imageProvider: NetworkImage(imageUrl),
                                    child: Image.network(
                                      imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        color: AppTheme.primaryLight,
                                        alignment: Alignment.center,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                          size: 48,
                                          color: AppTheme.textSubtle,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Kamar ${room.roomNumber}',
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.foregroundColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      RoomTypes.displayName(room.roomType),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sewa bulanan',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${Formatters.formatCurrency(room.price)} / bulan',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Fasilitas',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.foregroundColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    RoomFacilitiesCard(facilities: room.facilities),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: KosMateButton.primary(
                  label: 'Pesan kamar ini',
                  icon: Icons.event_available_outlined,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _showBookingRequestDialog(room);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBookingRequestDialog(RoomModel room) {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    final notesController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderMedium,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pesan Kamar',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.foregroundColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.house.houseName} • Kamar ${room.roomNumber}',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.meeting_room_outlined,
                          color: AppTheme.accentColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kamar ${room.roomNumber} (${RoomTypes.displayName(room.roomType)})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppTheme.foregroundColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${Formatters.formatCurrency(room.price)} / bulan',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                const Text(
                  'Tanggal Mulai Sewa yang Diinginkan *',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 90)),
                    );
                    if (picked != null) {
                      setModalState(() => selectedDate = picked);
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.borderMedium),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          Formatters.formatDate(selectedDate),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                          color: AppTheme.accentColor,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'Catatan untuk Pemilik (Opsional)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Contoh: Mahasiswa Telkom University, membawa sepeda motor...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSubtle,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppTheme.borderMedium,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppTheme.borderMedium,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppTheme.accentColor,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: AppTheme.textMuted,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Permintaan pemesanan Anda akan ditinjau oleh pemilik rumah kos. Masa sewa dimulai setelah permintaan disetujui.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                Row(
                  children: [
                    Expanded(
                      child: KosMateCancelButton(
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.pop(ctx),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isSubmitting
                            ? null
                            : () async {
                                setModalState(() => _isSubmitting = true);
                                final messenger = ScaffoldMessenger.of(context);
                                final nav = Navigator.of(context);
                                try {
                                  await _bookingService.createBooking(
                                    userId: widget.user.userId,
                                    roomId: room.roomId,
                                    requestDate: selectedDate,
                                    notes:
                                        notesController.text.trim().isNotEmpty
                                        ? notesController.text.trim()
                                        : null,
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  nav.pop(true);
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Permintaan pemesanan berhasil dikirim. Pemilik rumah kos akan meninjaunya.',
                                      ),
                                      backgroundColor: AppTheme.successColor,
                                    ),
                                  );
                                } catch (e) {
                                  setModalState(() => _isSubmitting = false);
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Terjadi kesalahan: ${userFacingError(e)}',
                                      ),
                                    ),
                                  );
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Ajukan Pemesanan',
                                style: TextStyle(
                                  fontFamily: 'Roboto',
                                  fontWeight: FontWeight.w700,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackground,
      appBar: KosMateAppBar(
        title: widget.house.houseName,
        showBackButton: true,
        showLogo: false,
      ),
      body: RefreshIndicator(
        onRefresh: () async => _loadRoom(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 64,
                            height: 64,
                            color: AppTheme.borderLight,
                            child:
                                widget.house.thumbnailUrl != null &&
                                    widget.house.thumbnailUrl!.trim().isNotEmpty
                                ? ZoomableImage(
                                    imageProvider: NetworkImage(
                                      widget.house.thumbnailUrl!.trim(),
                                    ),
                                    child: Image.network(
                                      widget.house.thumbnailUrl!.trim(),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.home_work_outlined,
                                        color: AppTheme.textSubtle,
                                      ),
                                    ),
                                  )
                                : const Icon(
                                    Icons.home_work_outlined,
                                    color: AppTheme.textSubtle,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.house.houseName,
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.foregroundColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.house.houseAddress,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.house.description != null &&
                        widget.house.description!.trim().isNotEmpty) ...[
                      const Divider(height: 20, color: AppTheme.surfaceLight),
                      Text(
                        widget.house.description!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OwnerInformationCard(owner: widget.house.owner),
              const SizedBox(height: 20),

              const Text(
                'Kamar Tersedia',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.foregroundColor,
                ),
              ),
              const SizedBox(height: 12),

              FutureBuilder<List<RoomModel>>(
                future: _roomsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }

                  final rooms = snapshot.data ?? [];
                  if (rooms.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      alignment: Alignment.center,
                      child: const Column(
                        children: [
                          Icon(
                            Icons.meeting_room_outlined,
                            size: 40,
                            color: AppTheme.borderMedium,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Saat ini tidak ada kamar tersedia di rumah kos ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (widget.initialRoomId != null && !_didOpenInitialRoom) {
                    _didOpenInitialRoom = true;
                    RoomModel? initialRoom;
                    for (final room in rooms) {
                      if (room.roomId == widget.initialRoomId) {
                        initialRoom = room;
                        break;
                      }
                    }
                    if (initialRoom != null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _showRoomDetails(initialRoom!);
                      });
                    }
                  }

                  final roomTypes = <String>{
                    'All',
                    ...rooms
                        .map((r) => RoomTypes.displayName(r.roomType))
                        .where((t) => t.isNotEmpty),
                  }.toList();

                  final sortOptions = [
                    KosMateSortOption<RoomModel>(
                      id: 'price_asc',
                      label: 'Harga: Terendah ke Tertinggi',
                      comparator: (a, b) => a.price.compareTo(b.price),
                    ),
                    KosMateSortOption<RoomModel>(
                      id: 'price_desc',
                      label: 'Harga: Tertinggi ke Terendah',
                      comparator: (a, b) => b.price.compareTo(a.price),
                    ),
                    KosMateSortOption<RoomModel>(
                      id: 'room_asc',
                      label: 'Kamar # (A–Z)',
                      comparator: (a, b) => a.roomNumber
                          .toLowerCase()
                          .compareTo(b.roomNumber.toLowerCase()),
                    ),
                  ];

                  final filteredRoom = rooms.where((r) {
                    if (_selectedTypeFilter != 'All' &&
                        RoomTypes.displayName(r.roomType) !=
                            _selectedTypeFilter) {
                      return false;
                    }
                    if (_searchQuery.isNotEmpty) {
                      final q = _searchQuery.toLowerCase();
                      return r.roomNumber.toLowerCase().contains(q) ||
                          r.roomType.toLowerCase().contains(q) ||
                          (r.facilities?.toLowerCase().contains(q) ?? false);
                    }
                    return true;
                  }).toList();

                  final selectedSort = sortOptions.firstWhere(
                    (s) => s.id == _sortId,
                    orElse: () => sortOptions.first,
                  );
                  filteredRoom.sort(selectedSort.comparator);

                  final paged = paginateList(filteredRoom, _page, _pageSize);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KosMateSearchField(
                        controller: _searchController,
                        hintText: 'Cari nomor kamar, tipe, atau fasilitas...',
                        onChanged: (val) => setState(() {
                          _searchQuery = val.trim();
                          _page = 1;
                        }),
                      ),
                      const SizedBox(height: 10),
                      KosMateFilterSortBar<RoomModel>(
                        filterOptions: roomTypes,
                        selectedFilter: roomTypes.contains(_selectedTypeFilter)
                            ? _selectedTypeFilter
                            : 'All',
                        onFilterChanged: (val) => setState(() {
                          _selectedTypeFilter = val;
                          _page = 1;
                        }),
                        sortOptions: sortOptions,
                        selectedSortId: _sortId,
                        onSortChanged: (val) => setState(() {
                          _sortId = val;
                          _page = 1;
                        }),
                        totalCount: filteredRoom.length,
                        itemLabel: 'kamar',
                      ),
                      const SizedBox(height: 12),
                      if (filteredRoom.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          alignment: Alignment.center,
                          child: const Text(
                            'Tidak ada kamar yang sesuai dengan pencarian atau filter.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                        )
                      else ...[
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: paged.pageItems.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final r = paged.pageItems[index];
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.borderLight),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _showRoomDetails(r),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: AppTheme.primaryLight,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.meeting_room_outlined,
                                            color: AppTheme.accentColor,
                                            size: 26,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Kamar ${r.roomNumber}',
                                                style: const TextStyle(
                                                  fontFamily: 'Roboto',
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppTheme.foregroundColor,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                RoomTypes.displayName(
                                                  r.roomType,
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: AppTheme.textMuted,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${Formatters.formatCurrency(r.price)} / bulan',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.primaryColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        ElevatedButton(
                                          onPressed: () =>
                                              _showBookingRequestDialog(r),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                AppTheme.accentColor,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 10,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                          child: const Text(
                                            'Book',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        KosMatePaginationBar(
                          currentPage: paged.safePage,
                          totalPages: paged.totalPages,
                          totalItems: filteredRoom.length,
                          startIndex: paged.startIndex,
                          endIndex: paged.endIndex,
                          pageSize: _pageSize,
                          onPageChanged: (p) => setState(() => _page = p),
                          onPageSizeChanged: (s) => setState(() {
                            _pageSize = s;
                            _page = 1;
                          }),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
