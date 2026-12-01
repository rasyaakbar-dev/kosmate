import 'package:flutter/material.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/complaint_response_sheet.dart';
import '../../../../core/widgets/kosmate_components.dart';
import '../../../../core/widgets/list_controls.dart';
import '../../../../models/complaint_model.dart';

class OwnerComplaintsSheet extends StatefulWidget {
  final int ownerId;

  const OwnerComplaintsSheet({super.key, required this.ownerId});

  @override
  State<OwnerComplaintsSheet> createState() => OwnerComplaintsSheetState();
}

class OwnerComplaintsSheetState extends State<OwnerComplaintsSheet> {
  final _complaintService = sl.complaint;
  final _searchController = TextEditingController();

  List<ComplaintModel> _allComplaints = [];
  List<ComplaintModel> _filteredComplaints = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _selectedFilter = 'All';
  String _sortId = 'newest';
  int _page = 1;
  int _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _loadComplaints();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadComplaints() async {
    setState(() => _isLoading = true);
    try {
      final complaints = await _complaintService.getComplaintsForOwner(
        widget.ownerId,
      );
      if (mounted) {
        setState(() {
          _allComplaints = complaints;
          _applyFilter();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<KosMateSortOption<ComplaintModel>> get _sortOptions => [
    KosMateSortOption<ComplaintModel>(
      id: 'newest',
      label: 'Terbaru',
      comparator: (a, b) => b.date.compareTo(a.date),
    ),
    KosMateSortOption<ComplaintModel>(
      id: 'oldest',
      label: 'Terlama',
      comparator: (a, b) => a.date.compareTo(b.date),
    ),
    KosMateSortOption<ComplaintModel>(
      id: 'priority',
      label: 'Prioritas (Tinggi–Rendah)',
      comparator: (a, b) => b.priority.index.compareTo(a.priority.index),
    ),
    KosMateSortOption<ComplaintModel>(
      id: 'room',
      label: 'Kamar # (A–Z)',
      comparator: (a, b) => (a.room?.roomNumber ?? '${a.roomId}')
          .toLowerCase()
          .compareTo((b.room?.roomNumber ?? '${b.roomId}').toLowerCase()),
    ),
  ];

  void _applyFilter() {
    var list = List<ComplaintModel>.from(_allComplaints);

    if (_selectedFilter == 'Terbuka') {
      list = list.where((c) => c.status == ComplaintStatus.pending).toList();
    } else if (_selectedFilter == 'Sedang Diproses') {
      list = list.where((c) => c.status == ComplaintStatus.inProgress).toList();
    } else if (_selectedFilter == 'Resolved') {
      list = list.where((c) => c.status == ComplaintStatus.resolved).toList();
    } else if (_selectedFilter == 'Rejected') {
      list = list.where((c) => c.status == ComplaintStatus.rejected).toList();
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((c) {
        final title = c.title.toLowerCase();
        final desc = c.description.toLowerCase();
        final tenant = c.user?.name.toLowerCase() ?? '';
        final room = c.room?.roomNumber.toLowerCase() ?? '';
        return title.contains(q) ||
            desc.contains(q) ||
            tenant.contains(q) ||
            room.contains(q);
      }).toList();
    }

    final selectedSort = _sortOptions.firstWhere(
      (s) => s.id == _sortId,
      orElse: () => _sortOptions.first,
    );
    list.sort(selectedSort.comparator);

    _filteredComplaints = list;
  }

  void _showComplaintResponseDialog(ComplaintModel complaint) {
    ComplaintResponseSheet.show(context, complaint, onUpdated: _loadComplaints);
  }

  String _roomGroupLabel(ComplaintModel complaint) {
    final roomNumber = complaint.room?.roomNumber;
    final roomLabel = roomNumber == null || roomNumber.isEmpty
        ? 'Kamar ${complaint.roomId}'
        : 'Kamar $roomNumber';
    final houseName = complaint.room?.house?.houseName;
    return houseName == null || houseName.isEmpty
        ? roomLabel
        : '$houseName • $roomLabel';
  }

  @override
  Widget build(BuildContext context) {
    final complaintsByRoom = <int, List<ComplaintModel>>{};
    for (final complaint in _filteredComplaints) {
      complaintsByRoom.putIfAbsent(complaint.roomId, () => []).add(complaint);
    }

    final roomIds = complaintsByRoom.keys.toList()
      ..sort((a, b) {
        final labelComparison = _roomGroupLabel(complaintsByRoom[a]!.first)
            .toLowerCase()
            .compareTo(
              _roomGroupLabel(complaintsByRoom[b]!.first).toLowerCase(),
            );
        return labelComparison != 0 ? labelComparison : a.compareTo(b);
      });
    final groupedComplaints = [
      for (final roomId in roomIds) ...complaintsByRoom[roomId]!,
    ];
    final paged = paginateList(groupedComplaints, _page, _pageSize);
    final entries = <({String? roomLabel, ComplaintModel? complaint})>[];
    int? previousRoomId;
    for (final complaint in paged.pageItems) {
      if (complaint.roomId != previousRoomId) {
        entries.add((roomLabel: _roomGroupLabel(complaint), complaint: null));
        previousRoomId = complaint.roomId;
      }
      entries.add((roomLabel: null, complaint: complaint));
    }

    final openCount = _allComplaints
        .where(
          (c) =>
              c.status == ComplaintStatus.pending ||
              c.status == ComplaintStatus.inProgress,
        )
        .length;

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
                        'Keluhan',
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
                    IconButton(
                      icon: const Icon(Icons.close, color: AppTheme.textMuted),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: KosMateSearchField(
                  controller: _searchController,
                  hintText: 'Cari berdasarkan judul, penyewa, atau kamar...',
                  fillColor: AppTheme.surfaceLight,
                  onChanged: (val) => setState(() {
                    _searchQuery = val.trim();
                    _page = 1;
                    _applyFilter();
                  }),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: KosMateFilterSortBar<ComplaintModel>(
                  filterOptions: const [
                    'All',
                    'Terbuka',
                    'Sedang Diproses',
                    'Resolved',
                    'Rejected',
                  ],
                  selectedFilter: _selectedFilter,
                  onFilterChanged: (val) => setState(() {
                    _selectedFilter = val;
                    _page = 1;
                    _applyFilter();
                  }),
                  sortOptions: _sortOptions,
                  selectedSortId: _sortId,
                  onSortChanged: (val) => setState(() {
                    _sortId = val;
                    _page = 1;
                    _applyFilter();
                  }),
                  totalCount: _filteredComplaints.length,
                  itemLabel:
                      '${_filteredComplaints.length} keluhan • $openCount terbuka',
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _filteredComplaints.isEmpty
                    ? KosMateEmptyState(
                        icon: Icons.build_circle_outlined,
                        title: 'Keluhan tidak ditemukan',
                        subtitle: _selectedFilter != 'All'
                            ? 'Tidak ada keluhan yang sesuai dengan filter "$_selectedFilter".'
                            : 'Laporan perbaikan penyewa akan ditampilkan di sini.',
                        plain: true,
                      )
                    : ListView.builder(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 6,
                        ),
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final entry = entries[index];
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
                          final tenant = c.user?.name ?? 'Penyewa';

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(
                                color: AppTheme.borderLight,
                                width: 1.1,
                              ),
                            ),
                            child: InkWell(
                              onTap: () => _showComplaintResponseDialog(c),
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
                                        Icons.build_rounded,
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
                                            c.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: 'Roboto',
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textDark,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            tenant,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    KosMateStatusChip.fromComplaintStatus(
                                      c.status,
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppTheme.accentColor,
                                      size: 22,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (!_isLoading && _filteredComplaints.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: KosMatePaginationBar(
                    currentPage: paged.safePage,
                    totalPages: paged.totalPages,
                    totalItems: groupedComplaints.length,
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
        );
      },
    );
  }
}
