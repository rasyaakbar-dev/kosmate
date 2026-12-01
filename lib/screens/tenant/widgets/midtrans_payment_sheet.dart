import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/kosmate_components.dart';
import '../../../core/widgets/zoomable_image.dart';
import '../../../models/payment_model.dart';

import 'package:kosmate/core/errors/user_facing_error.dart';

class MidtransPaymentSheet extends StatefulWidget {
  final PaymentModel payment;
  final VoidCallback onPaymentSuccess;

  const MidtransPaymentSheet({
    super.key,
    required this.payment,
    required this.onPaymentSuccess,
  });

  @override
  State<MidtransPaymentSheet> createState() => _MidtransPaymentSheetState();
}

class _MidtransPaymentSheetState extends State<MidtransPaymentSheet> {
  final _paymentService = sl.payment;
  late PaymentModel _currentPayment;
  bool _isCheckingStatus = false;
  bool _isCancelling = false;

  @override
  void initState() {
    super.initState();
    _currentPayment = widget.payment;
  }

  Future<void> _checkStatus() async {
    setState(() => _isCheckingStatus = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final updated = await _paymentService.syncPaymentStatusWithMidtrans(
        _currentPayment,
      );
      if (!mounted) return;
      setState(() {
        _currentPayment = updated;
        _isCheckingStatus = false;
      });

      if (updated.status == PaymentStatus.paid) {
        widget.onPaymentSuccess();
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppTheme.successColor,
              content: Text('Pembayaran dikonfirmasi. Tagihan kini LUNAS.'),
            ),
          );
        }
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Pembayaran masih menunggu. Silakan pindai kode atau selesaikan pembayaran melalui GoPay/QRIS.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCheckingStatus = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text('Gagal memeriksa status. ${userFacingError(e)}'),
          ),
        );
      }
    }
  }

  Future<void> _cancelPayment() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Sesi Pembayaran?'),
        content: const Text(
          'Tindakan ini akan membatalkan transaksi Midtrans. Anda dapat memulai kembali kapan saja.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.destructiveColor,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Ya, Batalkan',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await _paymentService.cancelMidtransPayment(_currentPayment);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaksi pembayaran dibatalkan.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCancelling = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: ${userFacingError(e)}')),
        );
      }
    }
  }

  void _copyDeeplink() {
    if (_currentPayment.deeplinkUrl != null) {
      Clipboard.setData(ClipboardData(text: _currentPayment.deeplinkUrl!));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tautan pembayaran GoPay disalin.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final qrUrl = _currentPayment.qrCodeUrl;
    final orderId =
        _currentPayment.orderId ?? 'KOSMATE-INV-${_currentPayment.paymentId}';

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Pembayaran GoPay / QRIS',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.foregroundColor,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppTheme.textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.borderColor.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Pembayaran',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        Formatters.formatCurrency(_currentPayment.amount),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'ID Pesanan',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SelectableText(
                          orderId,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            if (qrUrl != null && qrUrl.isNotEmpty) ...[
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.borderMedium,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      ZoomableImage(
                        imageProvider: NetworkImage(qrUrl),
                        child: Image.network(
                          qrUrl,
                          width: 210,
                          height: 210,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return const SizedBox(
                              width: 210,
                              height: 210,
                              child: Center(child: CircularProgressIndicator()),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return const SizedBox(
                              width: 210,
                              height: 210,
                              child: Center(
                                child: Text(
                                  'Gagal memuat gambar kode QR.\nPeriksa koneksi internet Anda.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.destructiveColor,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            size: 18,
                            color: AppTheme.textMuted,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Pindai dengan Gojek atau aplikasi QRIS',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'Mendukung Gojek, GoPay, OVO, DANA, ShopeePay, BCA, Livin, dan lainnya.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ),
            ] else ...[
              const Center(child: CircularProgressIndicator()),
            ],

            const SizedBox(height: 24),

            if (_currentPayment.deeplinkUrl != null) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  side: const BorderSide(color: AppTheme.accentColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(
                  Icons.open_in_new,
                  size: 20,
                  color: AppTheme.accentColor,
                ),
                label: const Text(
                  'Salin Tautan GoPay / URL Simulator',
                  style: TextStyle(
                    color: AppTheme.accentColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: _copyDeeplink,
              ),
              const SizedBox(height: 12),
            ],

            KosMateButton.primary(
              label: 'Saya Sudah Membayar (Periksa Status)',
              icon: Icons.refresh_rounded,
              isLoading: _isCheckingStatus,
              onPressed: _checkStatus,
            ),
            const SizedBox(height: 10),

            TextButton.icon(
              icon: const Icon(
                Icons.cancel_outlined,
                size: 18,
                color: AppTheme.textMuted,
              ),
              label: Text(
                _isCancelling ? 'Cancelling...' : 'Batalkan sesi pembayaran',
                style: const TextStyle(color: AppTheme.textMuted),
              ),
              onPressed: _isCancelling ? null : _cancelPayment,
            ),
          ],
        ),
      ),
    );
  }
}
