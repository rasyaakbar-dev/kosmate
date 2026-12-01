import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/kosmate_app_bar.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../models/house_model.dart';
import '../../../models/user_model.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class AdminHouseFormScreen extends StatefulWidget {
  final HouseModel? house;

  const AdminHouseFormScreen({super.key, this.house});

  bool get isEditing => house != null;

  @override
  State<AdminHouseFormScreen> createState() => _AdminHouseFormScreenState();
}

class _AdminHouseFormScreenState extends State<AdminHouseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _houseService = sl.house;
  final _storageService = sl.storage;
  final _imagePicker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _addressController;
  late final TextEditingController _descriptionController;

  Uint8List? _selectedImageBytes;
  String _selectedImageExtension = 'jpg';
  String? _currentThumbnailUrl;

  int? _selectedOwnerId;
  List<UserModel> _owners = [];
  bool _isLoadingOwners = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final h = widget.house;
    _nameController = TextEditingController(text: h?.houseName ?? '');
    _addressController = TextEditingController(text: h?.houseAddress ?? '');
    _descriptionController = TextEditingController(text: h?.description ?? '');
    _currentThumbnailUrl = h?.thumbnailUrl;
    _selectedOwnerId = h?.ownerId;

    _loadOwners();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _selectedImageBytes = bytes;
          _selectedImageExtension = picked.name.split('.').last;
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

  void _showImageSourceModal() {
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
                'Unggah Foto Rumah Kos',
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
                Icons.photo_camera_outlined,
                color: AppTheme.accentColor,
              ),
              title: const Text('Ambil foto'),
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
              title: const Text('Pilih dari galeri'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_selectedImageBytes != null ||
                (_currentThumbnailUrl != null &&
                    _currentThumbnailUrl!.isNotEmpty))
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppTheme.destructiveColor,
                ),
                title: const Text(
                  'Hapus foto',
                  style: TextStyle(color: AppTheme.destructiveColor),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _selectedImageBytes = null;
                    _currentThumbnailUrl = null;
                  });
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _loadOwners() async {
    try {
      final owners = await sl.user.getAllUsers(roleFilter: UserRole.owner);
      owners.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );

      if (mounted) {
        setState(() {
          _owners = owners;
          if (_selectedOwnerId == null && owners.isNotEmpty) {
            _selectedOwnerId = owners.first.userId;
          }
          _isLoadingOwners = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingOwners = false);
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedOwnerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih pemilik rumah kos ini.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      String? thumb = _currentThumbnailUrl;
      if (_selectedImageBytes != null) {
        thumb = await _storageService.uploadHouseImage(
          widget.house?.houseId,
          _selectedImageBytes!,
          extension: _selectedImageExtension,
        );
      }

      if (widget.isEditing) {
        final updated = widget.house!.copyWith(
          houseName: _nameController.text.trim(),
          ownerId: _selectedOwnerId!,
          houseAddress: _addressController.text.trim(),
          description: _descriptionController.text.trim(),
          thumbnailUrl: thumb != null && thumb.isNotEmpty ? thumb : null,
        );
        await _houseService.updateHouse(updated);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Rumah kos berhasil diperbarui.'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      } else {
        final newHouse = HouseModel(
          houseId: 0,
          ownerId: _selectedOwnerId!,
          houseName: _nameController.text.trim(),
          houseAddress: _addressController.text.trim(),
          description: _descriptionController.text.trim(),
          thumbnailUrl: thumb != null && thumb.isNotEmpty ? thumb : null,
          createdAt: DateTime.now(),
        );
        await _houseService.createHouse(newHouse);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Rumah kos berhasil dibuat.'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan rumah kos. ${userFacingError(e)}'),
          backgroundColor: AppTheme.destructiveColor,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackground,
      appBar: KosMateAppBar(
        title: widget.isEditing ? 'Ubah Rumah Kos' : 'Tambah Rumah Kos',
        showBackButton: true,
      ),
      body: _isLoadingOwners
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Informasi rumah kos',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.foregroundColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Masukkan informasi rumah kos dan tentukan pemiliknya.',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 13,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 20),

                    const Text(
                      'Nama rumah kos *',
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
                        hintText: 'Contoh: Kos Melati',
                        prefixIcon: Icon(Icons.apartment_outlined),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Nama rumah kos wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Pemilik *',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      value: _selectedOwnerId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      items: _owners.map((o) {
                        return DropdownMenuItem<int>(
                          value: o.userId,
                          child: Text(
                            '${o.name} (${o.email})',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) =>
                          setState(() => _selectedOwnerId = val),
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Alamat *',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _addressController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Masukkan alamat rumah kos',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Alamat wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Deskripsi',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Tuliskan deskripsi singkat',
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Foto rumah kos (opsional)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _showImageSourceModal,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        height: 150,
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderMedium),
                        ),
                        child: _selectedImageBytes != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(11),
                                child: Image.memory(
                                  _selectedImageBytes!,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                ),
                              )
                            : (_currentThumbnailUrl != null &&
                                  _currentThumbnailUrl!.trim().isNotEmpty)
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(11),
                                child: Image.network(
                                  _currentThumbnailUrl!.trim(),
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 36,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ),
                              )
                            : const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 32,
                                    color: AppTheme.accentColor,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Ketuk untuk mengunggah foto rumah kos',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppTheme.textMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    Row(
                      children: [
                        Expanded(
                          child: KosMateCancelButton(
                            onPressed: _isSaving
                                ? null
                                : () => Navigator.pop(context),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: KosMateButton.primary(
                            label: widget.isEditing
                                ? 'Simpan Perubahan'
                                : 'Simpan Rumah Kos',
                            icon: Icons.save_outlined,
                            onPressed: _handleSave,
                            isLoading: _isSaving,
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
}
