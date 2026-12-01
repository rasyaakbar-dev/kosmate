import 'package:flutter/material.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/zoomable_image.dart';
import '../../../models/house_model.dart';
import '../../../models/room_model.dart';

class HouseCard extends StatelessWidget {
  final HouseModel house;
  final bool showOwnerInfo;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const HouseCard({
    super.key,
    required this.house,
    this.showOwnerInfo = false,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final roomService = sl.room;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 58,
                      height: 58,
                      color: AppTheme.borderLight,
                      child:
                          house.thumbnailUrl != null &&
                              house.thumbnailUrl!.trim().isNotEmpty
                          ? ZoomableImage(
                              imageProvider: NetworkImage(
                                house.thumbnailUrl!.trim(),
                              ),
                              child: Image.network(
                                house.thumbnailUrl!.trim(),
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
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          house.houseName,
                          style: const TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.foregroundColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          house.houseAddress,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (showOwnerInfo) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Pemilik: ${house.owner?.name ?? "Pemilik #${house.ownerId}"}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textSubtle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert,
                      color: AppTheme.textMuted,
                    ),
                    onSelected: (action) {
                      if (action == 'details') {
                        onTap();
                      } else if (action == 'edit') {
                        onEdit();
                      } else if (action == 'delete') {
                        onDelete();
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'details',
                        child: Row(
                          children: [
                            Icon(
                              Icons.visibility_outlined,
                              size: 18,
                              color: AppTheme.accentColor,
                            ),
                            SizedBox(width: 8),
                            Text('Lihat Detail & Kamar'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppTheme.textMuted,
                            ),
                            SizedBox(width: 8),
                            Text('Ubah Rumah Kos'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppTheme.destructiveColor,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Hapus Rumah Kos',
                              style: TextStyle(
                                color: AppTheme.destructiveColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 18, color: AppTheme.surfaceLight),

              FutureBuilder<List<RoomModel>>(
                future: roomService.getRoom(houseId: house.houseId),
                builder: (context, roomSnap) {
                  if (roomSnap.connectionState == ConnectionState.waiting) {
                    return const Center(child: LinearProgressIndicator());
                  }
                  final rooms = roomSnap.data ?? [];
                  if (rooms.isEmpty) {
                    return const Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: AppTheme.textSubtle,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Belum ada kamar yang ditambahkan ke rumah kos ini.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSubtle,
                          ),
                        ),
                      ],
                    );
                  }

                  final availableCount = rooms
                      .where((r) => r.status == RoomStatus.available)
                      .length;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${rooms.length} kamar total ($availableCount tersedia)',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const Text(
                        'Kelola >',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.accentColor,
                        ),
                      ),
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
