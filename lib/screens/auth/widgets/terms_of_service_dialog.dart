import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class TermsOfServiceDialog extends StatelessWidget {
  const TermsOfServiceDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const TermsOfServiceDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.gavel_rounded,
                        color: AppTheme.accentColor,
                        size: 24,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Syarat dan Ketentuan',
                        style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.foregroundColor,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textMuted),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Terakhir diperbarui: November 2026',
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 12,
                  color: AppTheme.textSubtle,
                ),
              ),
              const Divider(
                height: 24,
                thickness: 1,
                color: AppTheme.borderLight,
              ),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle('1. Penerimaan Syarat'),
                      _buildSectionBody(
                        'Dengan membuat akun dan menggunakan KosMate, Anda setuju untuk mematuhi Syarat dan Ketentuan ini. Jika Anda tidak menyetujui bagian mana pun dari ketentuan ini, Anda tidak diperkenankan menggunakan aplikasi.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('2. Akun dan Verifikasi Pengguna'),
                      _buildSectionBody(
                        '• Pengguna wajib memberikan informasi pendaftaran yang akurat, terkini, dan lengkap, termasuk nama sesuai identitas, nomor telepon yang valid, dan alamat email.\n'
                        '• Anda bertanggung jawab menjaga kerahasiaan informasi login dan seluruh aktivitas pada akun Anda.\n'
                        '• Pemilik wajib memiliki hak yang sah untuk mengelola dan menyewakan rumah kos yang didaftarkan.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('3. Pemesanan dan Hunian'),
                      _buildSectionBody(
                        '• Permintaan pemesanan kamar harus dikonfirmasi dan disetujui oleh pemilik rumah kos.\n'
                        '• Pemesanan yang disetujui merupakan perjanjian sewa yang mengikat selama jangka waktu yang dipilih.\n'
                        '• Status hunian kamar akan diperbarui secara otomatis setelah permintaan pemesanan disetujui.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('4. Pembayaran dan Tagihan'),
                      _buildSectionBody(
                        '• Pembayaran diproses dengan aman melalui gerbang pembayaran terintegrasi, termasuk Midtrans Core API dan dompet digital yang didukung.\n'
                        '• Penyewa wajib melunasi tagihan paling lambat pada tanggal jatuh tempo.\n'
                        '• Keterlambatan atau tagihan yang belum dibayar dapat dikenai denda atau berakibat pada pengakhiran perjanjian sewa sesuai peraturan rumah kos.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle(
                        '5. Peraturan Rumah Kos dan Keluhan Perbaikan',
                      ),
                      _buildSectionBody(
                        '• Penyewa wajib mematuhi peraturan rumah kos, jam malam, dan ketentuan area bersama.\n'
                        '• Masalah perbaikan atau perselisihan hendaknya segera dilaporkan melalui fitur Keluhan KosMate.\n'
                        '• Pemilik wajib meninjau dan menanggapi keluhan penyewa dalam waktu yang wajar.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('6. Privasi dan Perlindungan Data'),
                      _buildSectionBody(
                        'Privasi Anda sangat penting bagi kami. Data pribadi dan dokumen yang diunggah dienkripsi dan dikelola sesuai standar keamanan modern serta kebijakan Keamanan Tingkat Baris (RLS) PostgreSQL.',
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(
                height: 24,
                thickness: 1,
                color: AppTheme.borderLight,
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text(
                      'Batal',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text(
                      'Saya Setuju',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        fontWeight: FontWeight.w700,
                      ),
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

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Roboto',
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppTheme.foregroundColor,
      ),
    );
  }

  Widget _buildSectionBody(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 13,
          height: 1.5,
          color: AppTheme.textMuted,
        ),
      ),
    );
  }
}
