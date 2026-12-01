import 'package:flutter/material.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../core/widgets/list_controls.dart';
import '../../../core/widgets/zoomable_image.dart';
import '../../../models/user_model.dart';
import 'admin_user_detail_screen.dart';
import 'admin_user_form_screen.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class UserManagementTab extends StatefulWidget {
  final UserModel currentUser;

  const UserManagementTab({super.key, required this.currentUser});

  @override
  State<UserManagementTab> createState() => _UserManagementTabState();
}

class _UserManagementTabState extends State<UserManagementTab> {
  final _userService = sl.user;
  final _searchController = TextEditingController();

  late Future<List<UserModel>> _usersFuture;
  UserRole? _selectedRoleFilter;
  String _selectedRoleLabel = 'Semua Pengguna';
  String _sortId = 'newest';
  int _page = 1;
  int _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadUsers() {
    setState(() {
      _usersFuture = _userService.getAllUsers(
        roleFilter: _selectedRoleFilter,
        searchQuery: _searchController.text.trim(),
      );
    });
  }

  Future<void> _openAddUser() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AdminUserFormScreen()),
    );
    if (changed == true && mounted) {
      _loadUsers();
    }
  }

  Future<void> _openEditUser(UserModel user) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AdminUserFormScreen(user: user)),
    );
    if (changed == true && mounted) {
      _loadUsers();
    }
  }

  Future<void> _confirmDeleteUser(UserModel user) async {
    if (user.userId == widget.currentUser.userId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Anda tidak dapat menghapus akun sendiri saat masih masuk.',
          ),
          backgroundColor: AppTheme.warningColor,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Akun Pengguna'),
        content: Text(
          'Apakah Anda yakin ingin menghapus pengguna "${user.name}" (${user.email})?\n\n'
          'Seluruh catatan dan data pengguna ini akan dihapus secara permanen.',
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
        await _userService.deleteUser(user.userId);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Pengguna berhasil dihapus.'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        _loadUsers();
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan: ${userFacingError(e)}'),
            backgroundColor: AppTheme.destructiveColor,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sortOptions = [
      KosMateSortOption<UserModel>(
        id: 'newest',
        label: 'Terbaru',
        comparator: (a, b) => b.userId.compareTo(a.userId),
      ),
      KosMateSortOption<UserModel>(
        id: 'name_asc',
        label: 'Nama (A–Z)',
        comparator: (a, b) =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      ),
      KosMateSortOption<UserModel>(
        id: 'name_desc',
        label: 'Nama (Z–A)',
        comparator: (a, b) =>
            b.name.toLowerCase().compareTo(a.name.toLowerCase()),
      ),
      KosMateSortOption<UserModel>(
        id: 'role',
        label: 'Peran',
        comparator: (a, b) => a.role.name.compareTo(b.role.name),
      ),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Daftar Pengguna',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.foregroundColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              KosMateHeaderActionButton(
                icon: Icons.person_add_outlined,
                label: 'Tambah Pengguna',
                onPressed: _openAddUser,
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: KosMateSearchField(
            controller: _searchController,
            hintText: 'Cari berdasarkan nama, email, atau telepon...',
            onChanged: (_) {
              _page = 1;
              _loadUsers();
            },
          ),
        ),
        const SizedBox(height: 10),

        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => _loadUsers(),
            child: FutureBuilder<List<UserModel>>(
              future: _usersFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rawUsers = List<UserModel>.from(snapshot.data ?? []);
                final selectedSort = sortOptions.firstWhere(
                  (s) => s.id == _sortId,
                  orElse: () => sortOptions.first,
                );
                rawUsers.sort(selectedSort.comparator);
                final paged = paginateList(rawUsers, _page, _pageSize);

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: KosMateFilterSortBar<UserModel>(
                        filterOptions: const [
                          'Semua Pengguna',
                          'Penyewa',
                          'Pemilik',
                          'Administrator',
                        ],
                        selectedFilter: _selectedRoleLabel,
                        onFilterChanged: (val) {
                          setState(() {
                            _selectedRoleLabel = val;
                            _page = 1;
                            if (val == 'Penyewa') {
                              _selectedRoleFilter = UserRole.tenant;
                            } else if (val == 'Pemilik') {
                              _selectedRoleFilter = UserRole.owner;
                            } else if (val == 'Administrator') {
                              _selectedRoleFilter = UserRole.admin;
                            } else {
                              _selectedRoleFilter = null;
                            }
                            _loadUsers();
                          });
                        },
                        sortOptions: sortOptions,
                        selectedSortId: _sortId,
                        onSortChanged: (val) => setState(() {
                          _sortId = val;
                          _page = 1;
                        }),
                        totalCount: rawUsers.length,
                        itemLabel: 'pengguna',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: rawUsers.isEmpty
                          ? const KosMateEmptyState(
                              icon: Icons.people_outline,
                              title: 'Pengguna tidak ditemukan',
                              subtitle: 'Coba sesuaikan kata pencarian atau filter Anda.',
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              itemCount: paged.pageItems.length,
                              itemBuilder: (context, idx) {
                                final u = paged.pageItems[idx];
                                return Card(
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(
                                      color: AppTheme.borderLight,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: InkWell(
                                    onTap: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AdminUserDetailScreen(
                                            user: u,
                                            currentUser: widget.currentUser,
                                          ),
                                        ),
                                      );
                                      if (mounted) _loadUsers();
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          ZoomableImage(
                                            imageProvider:
                                                u.avatarUrl != null &&
                                                    u.avatarUrl!.isNotEmpty
                                                ? NetworkImage(u.avatarUrl!)
                                                : null,
                                            child: CircleAvatar(
                                              radius: 22,
                                              backgroundColor: AppTheme
                                                  .primaryColor
                                                  .withValues(alpha: 0.12),
                                              backgroundImage:
                                                  (u.avatarUrl != null &&
                                                      u.avatarUrl!.isNotEmpty)
                                                  ? NetworkImage(u.avatarUrl!)
                                                  : null,
                                              child:
                                                  (u.avatarUrl == null ||
                                                      u.avatarUrl!.isEmpty)
                                                  ? Text(
                                                      u.name.isNotEmpty
                                                          ? u.name[0]
                                                                .toUpperCase()
                                                          : 'U',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: AppTheme
                                                            .primaryColor,
                                                      ),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        u.name,
                                                        style: const TextStyle(
                                                          fontFamily: 'Roboto',
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: AppTheme
                                                              .foregroundColor,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    _buildRoleBadge(u.role),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  u.email,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: AppTheme.textMuted,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                if (u.phone.isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    u.phone,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          AppTheme.textSubtle,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right,
                                            color: AppTheme.textMuted,
                                            size: 20,
                                          ),
                                          PopupMenuButton<String>(
                                            icon: const Icon(
                                              Icons.more_vert,
                                              color: AppTheme.textMuted,
                                            ),
                                            onSelected: (action) {
                                              if (action == 'edit') {
                                                _openEditUser(u);
                                              } else if (action == 'delete') {
                                                _confirmDeleteUser(u);
                                              }
                                            },
                                            itemBuilder: (ctx) => [
                                              const PopupMenuItem(
                                                value: 'edit',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.edit_outlined,
                                                      size: 18,
                                                      color: AppTheme.textDark,
                                                    ),
                                                    SizedBox(width: 8),
                                                    Text(
                                                      'Ubah Pengguna / Peran',
                                                    ),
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
                                                      color: AppTheme
                                                          .destructiveColor,
                                                    ),
                                                    SizedBox(width: 8),
                                                    Text(
                                                      'Hapus Pengguna',
                                                      style: TextStyle(
                                                        color: AppTheme
                                                            .destructiveColor,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    if (rawUsers.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: KosMatePaginationBar(
                          currentPage: paged.safePage,
                          totalPages: paged.totalPages,
                          totalItems: rawUsers.length,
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
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleBadge(UserRole role) {
    Color bg;
    Color fg;
    String label;

    switch (role) {
      case UserRole.admin:
        bg = AppTheme.destructiveLight;
        fg = AppTheme.destructiveColor;
        label = 'ADMINISTRATOR';
        break;
      case UserRole.owner:
        bg = AppTheme.warningLight;
        fg = AppTheme.warningColor;
        label = 'PEMILIK';
        break;
      case UserRole.tenant:
        bg = AppTheme.primaryLight;
        fg = AppTheme.primaryColor;
        label = 'PENYEWA';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
