import 'package:flutter/material.dart';

import '../../core/constants/room_types.dart';
import '../../core/di/service_locator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/kosmate_components.dart';
import '../../core/widgets/room_facilities_selector.dart';
import '../../core/widgets/zoomable_image.dart';
import '../../models/house_model.dart';
import '../../models/room_model.dart';
import '../../models/user_model.dart';
import '../admin/houses/admin_house_form_screen.dart';
import '../admin/rooms/admin_room_form_screen.dart';
import 'house_form_screen.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class HouseDetailScreen extends StatefulWidget {
  final HouseModel house;
  final UserModel currentUser;

  const HouseDetailScreen({
    super.key,
    required this.house,
    required this.currentUser,
  });

  @override
  State<HouseDetailScreen> createState() => _HouseDetailScreenState();
}

class _HouseDetailScreenState extends State<HouseDetailScreen> {
  late HouseModel _house;
  final _houseService = sl.house;
  final _roomService = sl.room;

  List<RoomModel> _rooms = [];
  bool _isLoading = true;

  bool get _canManage =>
      widget.currentUser.role == UserRole.admin ||
      widget.currentUser.userId == _house.ownerId;

  @override
  void initState() {
    super.initState();
    _house = widget.house;
    _loadHouseData();
  }

  Future<void> _loadHouseData() async {
    setState(() => _isLoading = true);
    try {
      final rooms = await _roomService.getRoom(houseId: _house.houseId);
      final refreshed = await _houseService.getHouseById(_house.houseId);
      if (mounted) {
        setState(() {
          _rooms = rooms;
          if (refreshed != null) _house = refreshed;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleEditHouse() async {
    if (widget.currentUser.role == UserRole.admin) {
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => AdminHouseFormScreen(house: _house)),
      );
      if (changed == true && mounted) {
        _loadHouseData();
      }
      return;
    }

    final updated = await Navigator.push<HouseModel>(
      context,
      MaterialPageRoute(
        builder: (_) => HouseFormScreen(house: _house, ownerId: _house.ownerId),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _house = updated);
      _loadHouseData();
    }
  }

  Future<void> _handleAddRoom() async {
    if (widget.currentUser.role == UserRole.admin) {
      final created = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => AdminRoomFormScreen(initialHouseId: _house.houseId),
        ),
      );
      if (created == true && mounted) {
        _loadHouseData();
      }
      return;
    }
    _showAddRoomDialog();
  }

  Future<void> _handleRoomTap(RoomModel room) async {
    if (widget.currentUser.role == UserRole.admin) {
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => AdminRoomFormScreen(room: room)),
      );
      if (changed == true && mounted) {
        _loadHouseData();
      }
    }
  }

  Future<void> _handleDeleteHouse() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Rumah Kos'),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${_house.houseName}"?\n\n'
          'Seluruh kamar dan catatan terkait juga akan dihapus secara permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.destructiveColor,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await _houseService.deleteHouse(_house.houseId);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Rumah kos berhasil dihapus.'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        if (mounted) Navigator.pop(context, true);
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus rumah kos. ${userFacingError(e)}'),
            backgroundColor: AppTheme.destructiveColor,
          ),
        );
      }
    }
  }

  void _showAddRoomDialog() {
    final numberCtrl = TextEditingController();
    final typeCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    var selectedFacilities = <String>[];
    RoomStatus selectedStatus = RoomStatus.available;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Tambah Kamar di ${_house.houseName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: numberCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nomor Kamar *',
                    hintText: 'Contoh: A-01, 102',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: typeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tipe Kamar *',
                    hintText: 'Contoh: Deluks, Standar, Tunggal',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Harga Bulanan (Rp) *',
                    hintText: 'Contoh: 1500000',
                  ),
                ),
                const SizedBox(height: 12),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Fasilitas (opsional)'),
                ),
                const SizedBox(height: 8),
                RoomFacilitiesSelector(
                  selectedFacilities: selectedFacilities,
                  onChanged: (facilities) {
                    setDialogState(() => selectedFacilities = facilities);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<RoomStatus>(
                  isExpanded: true,
                  initialValue: selectedStatus,
                  decoration: const InputDecoration(labelText: 'Status Awal'),
                  items: RoomStatus.values
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(
                            s.displayName,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedStatus = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            KosMateCancelButton(
              isOutlined: false,
              onPressed: () => Navigator.pop(ctx),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      if (numberCtrl.text.trim().isEmpty ||
                          typeCtrl.text.trim().isEmpty ||
                          priceCtrl.text.trim().isEmpty) {
                        return;
                      }

                      final parsedPrice =
                          double.tryParse(priceCtrl.text.trim()) ?? 0;
                      setDialogState(() => isSaving = true);
                      final messenger = ScaffoldMessenger.of(context);

                      try {
                        await _roomService.createRoom(
                          RoomModel(
                            roomId: 0,
                            houseId: _house.houseId,
                            roomNumber: numberCtrl.text.trim(),
                            roomType: typeCtrl.text.trim(),
                            price: parsedPrice,
                            facilities: selectedFacilities.isNotEmpty
                                ? selectedFacilities.join(', ')
                                : null,
                            status: selectedStatus,
                          ),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        _loadHouseData();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Kamar berhasil dibuat.'),
                            backgroundColor: AppTheme.successColor,
                          ),
                        );
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Terjadi kesalahan: ${userFacingError(e)}',
                            ),
                          ),
                        );
                      }
                    },
              child: const Text(
                'Simpan Kamar',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      numberCtrl.dispose();
      typeCtrl.dispose();
      priceCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final availableRoom = _rooms
        .where((r) => r.status == RoomStatus.available)
        .length;
    final occupiedRoom = _rooms
        .where((r) => r.status == RoomStatus.occupied)
        .length;

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackground,
      appBar: AppBar(
        title: Text(
          _house.houseName,
          style: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppTheme.foregroundColor,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.foregroundColor),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_canManage) ...[
            IconButton(
              icon: const Icon(
                Icons.edit_outlined,
                color: AppTheme.accentColor,
              ),
              tooltip: 'Ubah Rumah Kos',
              onPressed: _handleEditHouse,
            ),
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                color: AppTheme.destructiveColor,
              ),
              tooltip: 'Hapus Rumah Kos',
              onPressed: _handleDeleteHouse,
            ),
          ],
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppTheme.borderLight, height: 1),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadHouseData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        height: 200,
                        width: double.infinity,
                        color: AppTheme.borderLight,
                        child:
                            _house.thumbnailUrl != null &&
                                _house.thumbnailUrl!.trim().isNotEmpty
                            ? ZoomableImage(
                                imageProvider: NetworkImage(
                                  _house.thumbnailUrl!.trim(),
                                ),
                                child: Image.network(
                                  _house.thumbnailUrl!.trim(),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      _buildFallbackBanner(),
                                ),
                              )
                            : _buildFallbackBanner(),
                      ),
                    ),
                    const SizedBox(height: 20),

                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on,
                                color: AppTheme.accentColor,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _house.houseAddress,
                                  style: const TextStyle(
                                    fontFamily: 'Roboto',
                                    fontSize: 15,
                                    color: AppTheme.textDark,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_house.description != null &&
                              _house.description!.trim().isNotEmpty) ...[
                            const Divider(
                              height: 20,
                              color: AppTheme.surfaceLight,
                            ),
                            Text(
                              _house.description!,
                              style: const TextStyle(
                                fontFamily: 'Roboto',
                                fontSize: 14,
                                height: 1.5,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                          if (_house.owner != null) ...[
                            const Divider(
                              height: 20,
                              color: AppTheme.surfaceLight,
                            ),
                            Row(
                              children: [
                                const Icon(
                                  Icons.person_pin,
                                  color: AppTheme.textSubtle,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Dikelola oleh: ${_house.owner!.name}',
                                  style: const TextStyle(
                                    fontFamily: 'Roboto',
                                    fontSize: 13,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        _buildStatTile(
                          label: 'Total Kamar',
                          count: _rooms.length.toString(),
                          color: AppTheme.primaryLight,
                          textColor: AppTheme.primaryColor,
                        ),
                        const SizedBox(width: 10),
                        _buildStatTile(
                          label: 'Terisi',
                          count: occupiedRoom.toString(),
                          color: AppTheme.destructiveLight,
                          textColor: AppTheme.destructiveColor,
                        ),
                        const SizedBox(width: 10),
                        _buildStatTile(
                          label: 'Tersedia',
                          count: availableRoom.toString(),
                          color: AppTheme.successLight,
                          textColor: AppTheme.successColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Kamar di Rumah Kos Ini',
                          style: TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.foregroundColor,
                          ),
                        ),
                        if (_canManage)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Tambah Kamar'),
                            onPressed: _handleAddRoom,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (_rooms.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(32),
                        alignment: Alignment.center,
                        child: Column(
                          children: [
                            const Icon(
                              Icons.meeting_room_outlined,
                              size: 48,
                              color: AppTheme.borderMedium,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Belum ada kamar yang terdaftar',
                              style: TextStyle(
                                fontFamily: 'Roboto',
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _canManage
                                  ? 'Pilih "Tambah Kamar" di atas untuk menambahkan kamar ke rumah kos ini.'
                                  : 'Kamar akan ditampilkan di sini setelah dicantumkan oleh pemilik.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.textSubtle,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _rooms.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final room = _rooms[index];
                          final isTersedia =
                              room.status == RoomStatus.available;

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _handleRoomTap(room),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppTheme.borderLight,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: isTersedia
                                            ? AppTheme.successLight
                                            : AppTheme.destructiveLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        Icons.bed_outlined,
                                        color: isTersedia
                                            ? AppTheme.successColor
                                            : AppTheme.destructiveColor,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Kamar ${room.roomNumber} (${RoomTypes.displayName(room.roomType)})',
                                            style: const TextStyle(
                                              fontFamily: 'Roboto',
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.foregroundColor,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${Formatters.formatCurrency(room.price)} / bulan',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: AppTheme.primaryColor,
                                            ),
                                          ),
                                          if (room.facilities != null &&
                                              room.facilities!
                                                  .trim()
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              room.facilities!,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.textSubtle,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isTersedia
                                            ? AppTheme.successLight
                                            : AppTheme.destructiveLight,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        room.status.displayName,
                                        style: TextStyle(
                                          fontFamily: 'Roboto',
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isTersedia
                                              ? AppTheme.successColor
                                              : AppTheme.destructiveColor,
                                        ),
                                      ),
                                    ),
                                    if (widget.currentUser.role ==
                                        UserRole.admin) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: AppTheme.textSubtle,
                                        size: 18,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildFallbackBanner() {
    return Container(
      color: AppTheme.borderLight,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.home_work_outlined,
              size: 48,
              color: AppTheme.textSubtle,
            ),
            SizedBox(height: 8),
            Text(
              'Rumah Kos',
              style: TextStyle(
                fontFamily: 'Roboto',
                color: AppTheme.textSubtle,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatTile({
    required String label,
    required String count,
    required Color color,
    required Color textColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Roboto',
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
