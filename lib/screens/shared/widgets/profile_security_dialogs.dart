import 'package:flutter/material.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/kosmate_components.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

void showChangePasswordDialog(BuildContext context) {
  final newPassCtrl = TextEditingController();
  final confirmPassCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  bool obscureNew = true;
  bool obscureConfirm = true;
  bool isSaving = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: AppTheme.accentColor),
            SizedBox(width: 10),
            Text(
              'Ubah Kata Sandi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: newPassCtrl,
                obscureText: obscureNew,
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Baru',
                  prefixIcon: const Icon(
                    Icons.vpn_key_outlined,
                    color: AppTheme.textMuted,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                    onPressed: () =>
                        setDialogState(() => obscureNew = !obscureNew),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Silakan masukkan kata sandi baru';
                  }
                  if (val.length < 6) {
                    return 'Kata sandi harus terdiri dari minimal 6 karakter';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmPassCtrl,
                obscureText: obscureConfirm,
                decoration: InputDecoration(
                  labelText: 'Konfirmasi Kata Sandi Baru',
                  prefixIcon: const Icon(
                    Icons.lock_clock_outlined,
                    color: AppTheme.textMuted,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                    onPressed: () =>
                        setDialogState(() => obscureConfirm = !obscureConfirm),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Silakan konfirmasi kata sandi Anda';
                  }
                  if (val != newPassCtrl.text) {
                    return 'Kata sandi tidak cocok';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          KosMateCancelButton(
            isOutlined: false,
            onPressed: isSaving ? null : () => Navigator.pop(ctx),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: isSaving
                ? null
                : () async {
                    if (!formKey.currentState!.validate()) return;
                    final messenger = ScaffoldMessenger.of(context);
                    final navigator = Navigator.of(ctx);
                    setDialogState(() => isSaving = true);
                    try {
                      await sl.auth.updatePassword(newPassCtrl.text.trim());
                      navigator.pop();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Kata sandi berhasil diubah.'),
                          backgroundColor: AppTheme.successColor,
                        ),
                      );
                    } catch (e) {
                      setDialogState(() => isSaving = false);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            'Gagal memperbarui kata sandi. ${userFacingError(e)}',
                          ),
                          backgroundColor: AppTheme.destructiveColor,
                        ),
                      );
                    }
                  },
            icon: isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.lock_reset, size: 18),
            label: const Text('Perbarui Kata Sandi'),
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    newPassCtrl.dispose();
    confirmPassCtrl.dispose();
  });
}

void showDeleteAccountDialog(
  BuildContext context, {
  required Future<void> Function() onConfirmed,
}) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppTheme.destructiveColor),
          SizedBox(width: 10),
          Text(
            'Hapus Akun',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.destructiveColor,
            ),
          ),
        ],
      ),
      content: const Text(
        'Apakah Anda yakin ingin menghapus akun secara permanen?\n\nTindakan ini tidak dapat dibatalkan. Seluruh data profil, riwayat pribadi, dan sesi aktif Anda akan dihapus.',
        style: TextStyle(fontSize: 14, color: AppTheme.textMuted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.destructiveColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () async {
            Navigator.pop(ctx);
            await onConfirmed();
          },
          icon: const Icon(Icons.delete_forever_outlined, size: 18),
          label: const Text('Hapus Permanen'),
        ),
      ],
    ),
  );
}
