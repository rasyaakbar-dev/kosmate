import 'package:flutter/material.dart';

import '../../../core/constants/supabase_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../core/widgets/private_storage_image.dart';
import '../../../models/complaint_model.dart';

class TenantComplaintDetailSheet extends StatelessWidget {
  final ComplaintModel complaint;
  final Future<bool> Function(ComplaintModel complaint) onDelete;

  const TenantComplaintDetailSheet({
    super.key,
    required this.complaint,
    required this.onDelete,
  });

  static Future<void> show(
    BuildContext context,
    ComplaintModel complaint, {
    required Future<bool> Function(ComplaintModel complaint) onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) =>
          TenantComplaintDetailSheet(complaint: complaint, onDelete: onDelete),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = complaint.status == ComplaintStatus.pending;
    final isResolved = complaint.status == ComplaintStatus.resolved;
    final attachmentPath = complaint.attachmentPath;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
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
              'Detail Keluhan',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.foregroundColor,
              ),
            ),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isResolved
                    ? AppTheme.successLight
                    : (isOpen
                          ? AppTheme.destructiveLight
                          : AppTheme.warningLight),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.build_rounded,
                    color: isResolved
                        ? AppTheme.successColor
                        : (isOpen
                              ? AppTheme.destructiveColor
                              : AppTheme.warningColor),
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          complaint.title,
                          style: TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isResolved
                                ? AppTheme.successColor
                                : (isOpen
                                      ? AppTheme.destructiveColor
                                      : AppTheme.warningColor),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          complaint.category.displayName,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  KosMateStatusChip.fromComplaintStatus(complaint.status),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Informasi keluhan',
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.foregroundColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildRow('Dikirim', Formatters.formatDate(complaint.date)),
                  const SizedBox(height: 8),
                  _buildRow('Kategori', complaint.category.displayName),
                  const SizedBox(height: 8),
                  _buildRow('Prioritas', complaint.priority.displayName),
                  const SizedBox(height: 8),
                  _buildRow(
                    'Kamar',
                    complaint.room != null
                        ? 'Kamar ${complaint.room!.roomNumber}'
                        : 'Kamar #${complaint.roomId}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Deskripsi',
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.foregroundColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    complaint.description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textDark,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (attachmentPath != null && attachmentPath.isNotEmpty) ...[
              const Text(
                'Lampiran',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.foregroundColor,
                ),
              ),
              const SizedBox(height: 8),
              PrivateStorageImage(
                bucketName: SupabaseConstants.complaintAttachmentsBucket,
                path: attachmentPath,
                height: 180,
              ),
              const SizedBox(height: 16),
            ],

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tanggapan pemilik',
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.foregroundColor,
                        ),
                      ),
                      Text(
                        complaint.response != null &&
                                complaint.response!.trim().isNotEmpty
                            ? 'Sudah ditanggapi'
                            : 'Menunggu',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    complaint.response != null &&
                            complaint.response!.trim().isNotEmpty
                        ? complaint.response!
                        : 'Belum ada tanggapan. Keluhan Anda sedang ditinjau oleh pemilik rumah kos.',
                    style: TextStyle(
                      fontSize: 13,
                      color:
                          complaint.response != null &&
                              complaint.response!.trim().isNotEmpty
                          ? AppTheme.textDark
                          : AppTheme.textMuted,
                      fontStyle:
                          complaint.response != null &&
                              complaint.response!.trim().isNotEmpty
                          ? FontStyle.normal
                          : FontStyle.italic,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            if (complaint.canBeDeletedByTenant) ...[
              SizedBox(
                width: double.infinity,
                child: KosMateButton.destructive(
                  label: 'Hapus keluhan',
                  icon: Icons.delete_outline,
                  onPressed: () async {
                    final deleted = await onDelete(complaint);
                    if (deleted && context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(
                  Icons.arrow_back,
                  size: 18,
                  color: AppTheme.accentColor,
                ),
                label: const Text('Kembali ke daftar keluhan'),
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  foregroundColor: AppTheme.accentColor,
                  side: const BorderSide(color: AppTheme.accentColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textDark,
            ),
          ),
        ),
      ],
    );
  }
}
