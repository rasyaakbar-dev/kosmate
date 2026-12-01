import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/kosmate_app_bar.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../models/user_model.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class AdminUserFormScreen extends StatefulWidget {
  final UserModel? user;

  const AdminUserFormScreen({super.key, this.user});

  bool get isEditing => user != null;

  @override
  State<AdminUserFormScreen> createState() => _AdminUserFormScreenState();
}

class _AdminUserFormScreenState extends State<AdminUserFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _userService = sl.user;
  final _storageService = sl.storage;
  final _imagePicker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final TextEditingController _phoneController;
  late UserRole _selectedRole;

  Uint8List? _selectedAvatarBytes;
  String _selectedAvatarExtension = 'jpg';
  String? _currentAvatarUrl;
  bool _resetAvatar = false;

  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    _nameController = TextEditingController(text: u?.name ?? '');
    _emailController = TextEditingController(text: u?.email ?? '');
    _passwordController = TextEditingController();
    _phoneController = TextEditingController(text: u?.phone ?? '');
    _selectedRole = u?.role ?? UserRole.tenant;
    _currentAvatarUrl = u?.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _selectedAvatarBytes = bytes;
          _selectedAvatarExtension = picked.name.split('.').last;
          _resetAvatar = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memilih gambar. ${userFacingError(e)}'),
            backgroundColor: AppTheme.destructiveColor,
          ),
        );
      }
    }
  }

  void _showAvatarSourceModal() {
    final hasAvatar =
        _selectedAvatarBytes != null ||
        (_currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'Ubah Foto Profil',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.foregroundColor,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: AppTheme.accentColor,
              ),
              title: const Text('Ambil Foto'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppTheme.accentColor,
              ),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (hasAvatar)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.destructiveColor,
                ),
                title: const Text(
                  'Hapus Foto',
                  style: TextStyle(color: AppTheme.destructiveColor),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _selectedAvatarBytes = null;
                    _currentAvatarUrl = null;
                    _resetAvatar = true;
                  });
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      if (widget.isEditing) {
        String? finalAvatarUrl = _currentAvatarUrl;

        if (_selectedAvatarBytes != null) {
          finalAvatarUrl = await _storageService.uploadAvatar(
            widget.user!.userId,
            _selectedAvatarBytes!,
            extension: _selectedAvatarExtension,
          );
        } else if (_resetAvatar) {
          finalAvatarUrl = '';
        }

        await _userService.updateUser(
          userId: widget.user!.userId,
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          role: _selectedRole,
          avatarUrl: finalAvatarUrl,
        );
        String? cleanupWarning;
        if (_resetAvatar || _selectedAvatarBytes != null) {
          try {
            await _storageService.deleteAvatar(
              widget.user!.userId,
              avatarUrl: _currentAvatarUrl,
            );
          } catch (e) {
            cleanupWarning =
                'Pengguna berhasil disimpan, tetapi foto sebelumnya tidak dapat dihapus. ${userFacingError(e)}';
          }
        }

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              cleanupWarning ?? 'Profil pengguna berhasil diperbarui.',
            ),
            backgroundColor: cleanupWarning == null
                ? AppTheme.successColor
                : AppTheme.warningColor,
          ),
        );
      } else {
        await _userService.createUser(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          phone: _phoneController.text.trim(),
          role: _selectedRole,
        );

        if (_selectedAvatarBytes != null) {
          try {
            final createdUser = await _userService.getUserByEmail(
              _emailController.text.trim(),
            );
            if (createdUser != null) {
              final uploadedUrl = await _storageService.uploadAvatar(
                createdUser.userId,
                _selectedAvatarBytes!,
                extension: _selectedAvatarExtension,
              );
              await _userService.updateAvatarUrl(
                userId: createdUser.userId,
                avatarUrl: uploadedUrl,
              );
            }
          } catch (_) {}
        }

        messenger.showSnackBar(
          const SnackBar(
            content: Text('Pengguna berhasil dibuat.'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan pengguna. ${userFacingError(e)}'),
          backgroundColor: AppTheme.destructiveColor,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ImageProvider? avatarImage;
    if (_selectedAvatarBytes != null) {
      avatarImage = MemoryImage(_selectedAvatarBytes!);
    } else if (_currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty) {
      avatarImage = NetworkImage(_currentAvatarUrl!);
    }

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackground,
      appBar: KosMateAppBar(
        title: widget.isEditing ? 'Ubah Pengguna' : 'Tambah Pengguna',
        showBackButton: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: AppTheme.primaryLight,
                          backgroundImage: avatarImage,
                          child: avatarImage == null
                              ? Text(
                                  _nameController.text.trim().isNotEmpty
                                      ? _nameController.text
                                            .trim()[0]
                                            .toUpperCase()
                                      : 'U',
                                  style: const TextStyle(
                                    fontSize: 36,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                )
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _showAvatarSourceModal,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.accentColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: _showAvatarSourceModal,
                      icon: const Icon(
                        Icons.photo_camera_outlined,
                        size: 16,
                        color: AppTheme.accentColor,
                      ),
                      label: const Text(
                        'Ubah Foto Profil',
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text(
                'Informasi pengguna',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.foregroundColor,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Masukkan informasi kontak pengguna dan tentukan peran akunnya.',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 18),

              const Text(
                'Nama lengkap *',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Budi Santoso',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Silakan masukkan nama';
                  }
                  return null;
                },
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),

              const Text(
                'Alamat email *',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _emailController,
                readOnly: widget.isEditing,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'pengguna@contoh.com',
                  prefixIcon: const Icon(Icons.email_outlined),
                  suffixIcon: widget.isEditing
                      ? const Icon(
                          Icons.lock_outline,
                          color: AppTheme.textMuted,
                          size: 18,
                        )
                      : null,
                  filled: true,
                  fillColor: widget.isEditing ? AppTheme.surfaceLight : null,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Silakan masukkan email';
                  }
                  if (!val.contains('@') || !val.contains('.')) {
                    return 'Alamat email tidak valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              const Text(
                'Nomor telepon',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  hintText: 'Contoh: 081234567890',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 16),

              if (!widget.isEditing) ...[
                const Text(
                  'Kata sandi awal *',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    hintText: 'Minimal 6 karakter',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: AppTheme.textMuted,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.length < 6) {
                      return 'Kata sandi harus terdiri dari minimal 6 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],

              DropdownButtonFormField<UserRole>(
                value: _selectedRole,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Peran akun',
                  prefixIcon: Icon(Icons.manage_accounts_outlined),
                ),
                items: UserRole.values
                    .map(
                      (role) => DropdownMenuItem(
                        value: role,
                        child: Row(
                          children: [
                            Icon(_roleIcon(role), size: 18),
                            const SizedBox(width: 10),
                            Text(role.displayName),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _isLoading
                    ? null
                    : (role) {
                        if (role != null) {
                          setState(() => _selectedRole = role);
                        }
                      },
              ),
              const SizedBox(height: 28),

              Row(
                children: [
                  Expanded(
                    child: KosMateCancelButton(
                      onPressed: _isLoading
                          ? null
                          : () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: KosMateButton.primary(
                      label: widget.isEditing
                          ? 'Simpan Perubahan'
                          : 'Buat Pengguna',
                      icon: Icons.save_outlined,
                      onPressed: _handleSave,
                      isLoading: _isLoading,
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

  IconData _roleIcon(UserRole role) => switch (role) {
    UserRole.admin => Icons.admin_panel_settings_outlined,
    UserRole.owner => Icons.home_work_outlined,
    UserRole.tenant => Icons.person_outline,
  };
}
