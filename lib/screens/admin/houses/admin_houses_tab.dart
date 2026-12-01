import 'package:flutter/material.dart';

import '../../../models/user_model.dart';
import '../../houses/widgets/house_rooms_manager_view.dart';
import '../rooms/admin_room_form_screen.dart';
import 'admin_house_form_screen.dart';

class AdminHousesTab extends StatelessWidget {
  final UserModel currentUser;
  final int? filterOwnerId;

  const AdminHousesTab({
    super.key,
    required this.currentUser,
    this.filterOwnerId,
  });

  bool get isOwnerMode => filterOwnerId != null;

  @override
  Widget build(BuildContext context) {
    return HouseRoomManagerView(
      filterOwnerId: filterOwnerId,
      title: isOwnerMode ? 'Rumah Kos & Kamar' : 'Rumah Kos Terdaftar',
      subtitle: 'Pilih rumah kos untuk melihat dan mengelola kamarnya',
      searchHint: 'Cari rumah kos berdasarkan nama, alamat, atau pemilik...',
      emptyHousesSubtitle:
          'Tambahkan rumah kos pertama untuk mulai mengelola kamar.',
      emptyRoomSubtitle: 'Tambahkan kamar agar dapat disewa.',
      showOwnerInfo: true,
      onAddHouse: (ctx) async {
        final created = await Navigator.push<bool>(
          ctx,
          MaterialPageRoute(builder: (_) => const AdminHouseFormScreen()),
        );
        return (changed: created == true, selectHouse: null);
      },
      onEditHouse: (ctx, house) async {
        final updated = await Navigator.push<bool>(
          ctx,
          MaterialPageRoute(builder: (_) => AdminHouseFormScreen(house: house)),
        );
        return updated == true;
      },
      onAddRoom: (ctx, targetHouseId) async {
        final created = await Navigator.push<bool>(
          ctx,
          MaterialPageRoute(
            builder: (_) => AdminRoomFormScreen(initialHouseId: targetHouseId),
          ),
        );
        return created == true;
      },
      onEditRoom: (ctx, room) async {
        final updated = await Navigator.push<bool>(
          ctx,
          MaterialPageRoute(builder: (_) => AdminRoomFormScreen(room: room)),
        );
        return updated == true;
      },
    );
  }
}
