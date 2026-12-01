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
                'Terakhir diperbarui: Desember 2026',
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
                        '• Pemilik wajib memiliki hak yang sah untuk mengelola dan menyewakan rumah kos yang didaftarkan, serta memastikan informasi kamar, harga, ketersediaan, dan peraturan yang dicantumkan akurat.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('3. Pemesanan dan Hunian'),
                      _buildSectionBody(
                        '• Permintaan pemesanan belum menjadi pemesanan aktif sampai disetujui oleh pemilik. Penyewa dapat membatalkan permintaan yang masih menunggu persetujuan.\n'
                        '• Setelah pemesanan disetujui, kamar ditandai terisi dan tagihan sewa dibuat. Jatuh tempo yang tercantum pada tagihan adalah acuan pembayaran. Untuk pemesanan baru, tagihan pertama dijadwalkan jatuh tempo 30 hari setelah persetujuan; tagihan berikutnya dijadwalkan bulanan.\n'
                        '• Untuk membatalkan pemesanan yang telah disetujui dalam 30 hari pertama sejak tanggal permintaan, tagihan pertama harus berstatus lunas.\n'
                        '• Setelah 30 hari pertama, apabila pembatalan dilakukan saat tersisa 7–14 hari sampai akhir bulan, tagihan bulan berjalan harus berstatus lunas. Di luar periode tersebut, aplikasi tidak mensyaratkan pelunasan tagihan bulan berjalan untuk mengajukan pembatalan.\n'
                        '• Pembatalan menghentikan penjadwalan tagihan bulanan berikutnya, tetapi tidak menghapus tagihan yang sudah terbit atau memproses pengembalian dana secara otomatis. Pengembalian dana, jika berlaku, perlu disepakati dengan pemilik dan mengikuti ketentuan penyedia pembayaran.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('4. Pembayaran dan Tagihan'),
                      _buildSectionBody(
                        '• Jumlah dan tanggal jatuh tempo pembayaran tercantum pada setiap tagihan. Penyewa wajib membayar paling lambat pada tanggal tersebut melalui metode yang tersedia di aplikasi.\n'
                        '• Jika pembayaran dilakukan melalui penyedia pembayaran seperti Midtrans, transaksi juga tunduk pada ketentuan penyedia tersebut. Jika bukti pembayaran diunggah, tagihan baru berstatus lunas setelah pembayaran diverifikasi dan statusnya diperbarui oleh pemilik atau administrator.\n'
                        '• Tagihan yang belum lunas setelah tanggal jatuh tempo dapat ditandai terlambat oleh aplikasi. Aplikasi tidak menghitung denda keterlambatan secara otomatis. Denda atau konsekuensi lain hanya berlaku jika disepakati secara terpisah dengan pemilik dan sesuai ketentuan yang berlaku.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle(
                        '5. Peraturan Rumah Kos dan Keluhan Perbaikan',
                      ),
                      _buildSectionBody(
                        '• Penyewa wajib mematuhi peraturan rumah kos, jam malam, dan ketentuan area bersama.\n'
                        '• Masalah perbaikan atau perselisihan dapat dilaporkan melalui fitur Keluhan KosMate. Pengguna dapat melihat status dan tanggapan yang dicatat di aplikasi.\n'
                        '• Fitur keluhan membantu komunikasi antara penyewa dan pemilik, tetapi tidak menjamin waktu tanggapan atau penyelesaian tertentu.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('6. Privasi dan Perlindungan Data'),
                      _buildSectionBody(
                        '• KosMate memproses informasi akun, rumah dan kamar, pemesanan, tagihan, keluhan, serta file yang Anda unggah untuk menyediakan fitur aplikasi. Akses ke data akun dan transaksi di aplikasi dibatasi sesuai peran pengguna.\n'
                        '• Foto profil, rumah, kamar, bukti pembayaran, dan lampiran keluhan yang diunggah dapat diakses oleh siapa pun yang memiliki tautan file. Jangan mengunggah informasi sensitif yang tidak diperlukan.\n'
                        '• Saat Anda menggunakan pembayaran melalui penyedia pihak ketiga, informasi transaksi yang diperlukan akan diproses oleh penyedia tersebut sesuai kebijakan privasinya. KosMate tidak menyatakan bahwa seluruh data atau file dienkripsi secara end-to-end.',
                      ),
                      const SizedBox(height: 16),

                      _buildSectionTitle('7. Penghapusan Akun'),
                      _buildSectionBody(
                        'Penghapusan akun menghapus profil dan data terkait yang dikelola aplikasi, lalu mengakhiri sesi Anda. File yang disimpan terpisah, data yang telah diproses penyedia pembayaran, atau salinan yang wajib disimpan berdasarkan ketentuan hukum dapat tetap tersimpan sesuai kebijakan penyimpanan masing-masing.',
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
