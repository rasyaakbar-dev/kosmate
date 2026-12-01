import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../core/errors/app_exception.dart';
import '../core/utils/formatters.dart';
import '../core/utils/json_helpers.dart';
import '../models/payment_model.dart';
import 'midtrans_service.dart';

class PaymentService {
  final SupabaseClient _client;
  final MidtransService _midtransService;

  static const String _selectWithRelations =
      '*, users!payment_user_id_fkey(*), room!payment_room_id_fkey(*, house!room_house_id_fkey(*))';

  PaymentService([MidtransService? midtransService, SupabaseClient? client])
    : _client = client ?? Supabase.instance.client,
      _midtransService = midtransService ?? MidtransService(client);

  Future<List<PaymentModel>> getPaymentsByUser(int userId) async {
    try {
      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .select(_selectWithRelations)
          .eq('user_id', userId)
          .order('due_date', ascending: false);

      return (response as List).mapToModel(PaymentModel.fromJson);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal memuat pembayaran pengguna.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Gagal memuat pembayaran pengguna.', cause: e);
    }
  }

  Future<List<PaymentModel>> getPaymentsForOwner(int ownerId) async {
    try {
      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .select(
            '*, users!payment_user_id_fkey(*), room!payment_room_id_fkey!inner(*, house!room_house_id_fkey!inner(*))',
          )
          .eq('room.house.owner_id', ownerId)
          .order('due_date', ascending: false);

      return (response as List).mapToModel(PaymentModel.fromJson);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal memuat pembayaran pemilik.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Gagal memuat pembayaran pemilik.', cause: e);
    }
  }

  Future<List<PaymentModel>> getAllPayments() async {
    try {
      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .select(_selectWithRelations)
          .order('due_date', ascending: false);

      return (response as List).mapToModel(PaymentModel.fromJson);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal memuat semua pembayaran.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Gagal memuat semua pembayaran.', cause: e);
    }
  }

  Future<PaymentModel?> getLatestPaymentForRoom(int roomId) async {
    try {
      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .select('*, users!payment_user_id_fkey(*)')
          .eq('room_id', roomId)
          .order('due_date', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response == null) return null;
      return PaymentModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal memuat pembayaran terbaru kamar.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException(
        'Gagal memuat pembayaran terbaru kamar.',
        cause: e,
      );
    }
  }

  Future<PaymentModel> updatePayment({
    required int paymentId,
    required int userId,
    required int roomId,
    required double amount,
    required DateTime dueDate,
    required PaymentStatus status,
    DateTime? paidDate,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'user_id': userId,
        'room_id': roomId,
        'amount': amount,
        'due_date': Formatters.toDateString(dueDate),
        'status': status.name,
        'paid_date': status == PaymentStatus.paid
            ? Formatters.toDateString(paidDate ?? DateTime.now())
            : null,
      };

      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .update(updateData)
          .eq('payment_id', paymentId)
          .select(_selectWithRelations)
          .single();

      return PaymentModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal memperbarui pembayaran.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Gagal memperbarui pembayaran.', cause: e);
    }
  }

  Future<void> deletePayment(int paymentId, {bool onlyUnpaid = false}) async {
    try {
      var query = _client
          .from(SupabaseConstants.paymentTable)
          .delete()
          .eq('payment_id', paymentId);

      if (onlyUnpaid) {
        query = query.inFilter('status', [
          PaymentStatus.pending.name,
          PaymentStatus.overdue.name,
        ]);
      }

      final deleted = await query.select('payment_id');
      if (deleted.isEmpty) {
        throw const ServiceException(
          'Pembayaran tidak dapat dihapus. Data mungkin tidak tersedia atau Anda tidak memiliki izin.',
        );
      }
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal menghapus pembayaran.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      if (e is ServiceException) rethrow;
      throw ServiceException('Gagal menghapus pembayaran.', cause: e);
    }
  }

  Future<PaymentModel> createPayment({
    required int userId,
    required int roomId,
    required double amount,
    required DateTime dueDate,
  }) async {
    try {
      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .insert({
            'user_id': userId,
            'room_id': roomId,
            'amount': amount,
            'due_date': Formatters.toDateString(dueDate),
            'status': PaymentStatus.pending.name,
          })
          .select(_selectWithRelations)
          .single();

      return PaymentModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal membuat tagihan pembayaran.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Gagal membuat tagihan pembayaran.', cause: e);
    }
  }

  Future<PaymentModel> submitReceipt({
    required int paymentId,
    required String receiptPath,
  }) async {
    try {
      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .update({'receipt_url': receiptPath})
          .eq('payment_id', paymentId)
          .select(_selectWithRelations)
          .single();

      return PaymentModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal mengirim bukti pembayaran.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Gagal mengirim bukti pembayaran.', cause: e);
    }
  }

  Future<PaymentModel> updatePaymentStatus({
    required int paymentId,
    required PaymentStatus status,
    DateTime? paidDate,
  }) async {
    try {
      final updateData = <String, dynamic>{'status': status.name};
      if (paidDate != null) {
        updateData['paid_date'] = Formatters.toDateString(paidDate);
      } else if (status == PaymentStatus.paid) {
        updateData['paid_date'] = Formatters.toDateString(DateTime.now());
      } else {
        updateData['paid_date'] = null;
      }

      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .update(updateData)
          .eq('payment_id', paymentId)
          .select(_selectWithRelations)
          .single();

      return PaymentModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Gagal memperbarui status pembayaran.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Gagal memperbarui status pembayaran.', cause: e);
    }
  }

  Future<PaymentModel> initiateMidtransPayment({
    required PaymentModel payment,
  }) async {
    try {
      if (payment.orderId != null && payment.qrCodeUrl != null) {
        return payment;
      }

      await _midtransService.chargePayment(payment.paymentId);
      return await _getPaymentById(payment.paymentId);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServiceException('Gagal memulai transaksi Midtrans.', cause: e);
    }
  }

  Future<PaymentModel> syncPaymentStatusWithMidtrans(
    PaymentModel payment,
  ) async {
    try {
      if (payment.orderId == null) {
        return payment;
      }

      await _midtransService.refreshPaymentStatus(payment.paymentId);
      return await _getPaymentById(payment.paymentId);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServiceException(
        'Gagal menyinkronkan status pembayaran dengan Midtrans.',
        cause: e,
      );
    }
  }

  Future<PaymentModel> cancelMidtransPayment(PaymentModel payment) async {
    try {
      if (payment.orderId != null) {
        await _midtransService.cancelPayment(payment.paymentId);
      }

      return await _getPaymentById(payment.paymentId);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServiceException(
        'Gagal membatalkan pembayaran Midtrans.',
        cause: e,
      );
    }
  }

  Future<PaymentModel> _getPaymentById(int paymentId) async {
    final response = await _client
        .from(SupabaseConstants.paymentTable)
        .select(_selectWithRelations)
        .eq('payment_id', paymentId)
        .single();
    return PaymentModel.fromJson(response);
  }

  Stream<List<PaymentModel>> streamPaymentsByUser(int userId) {
    return _client
        .from(SupabaseConstants.paymentTable)
        .stream(primaryKey: ['payment_id'])
        .eq('user_id', userId)
        .order('due_date', ascending: false)
        .asyncMap((_) => getPaymentsByUser(userId));
  }
}
