import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/supabase_constants.dart';
import '../core/errors/app_exception.dart';
import '../core/utils/formatters.dart';
import '../core/utils/json_helpers.dart';
import '../models/booking_model.dart';
import '../models/payment_model.dart';

class BookingService {
  final SupabaseClient _client;

  static const String _selectWithRelations =
      '*, users!booking_user_id_fkey(*), room!booking_room_id_fkey(*, house!room_house_id_fkey(*))';

  BookingService([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  Future<BookingModel> createBooking({
    required int userId,
    required int roomId,
    required DateTime requestDate,
    String? notes,
  }) async {
    try {
      final response = await _client
          .from(SupabaseConstants.bookingTable)
          .insert({
            'user_id': userId,
            'room_id': roomId,
            'request_date': Formatters.toDateString(requestDate),
            'status': BookingStatus.pending.name,
            'notes': notes,
          })
          .select(_selectWithRelations)
          .single();

      return BookingModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to submit booking request.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Failed to submit booking request.', cause: e);
    }
  }

  Future<List<BookingModel>> getBookingsByUser(int userId) async {
    try {
      final response = await _client
          .from(SupabaseConstants.bookingTable)
          .select(
            '*, users!booking_user_id_fkey(*), room!booking_room_id_fkey(*, house!room_house_id_fkey(*, users!house_owner_id_fkey(*)))',
          )
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return (response as List).mapToModel(BookingModel.fromJson);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to load user bookings.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Failed to load user bookings.', cause: e);
    }
  }

  Future<List<BookingModel>> getBookingsForOwner(int ownerId) async {
    try {
      final response = await _client
          .from(SupabaseConstants.bookingTable)
          .select(
            '*, users!booking_user_id_fkey(*), room!booking_room_id_fkey!inner(*, house!room_house_id_fkey!inner(*))',
          )
          .eq('room.house.owner_id', ownerId)
          .order('created_at', ascending: false);

      return (response as List).mapToModel(BookingModel.fromJson);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to load bookings for owner.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Failed to load bookings for owner.', cause: e);
    }
  }

  Future<List<BookingModel>> getBookingsByRoomIds(
    List<int> roomIds, {
    BookingStatus? status,
  }) async {
    if (roomIds.isEmpty) return const [];
    try {
      var query = _client
          .from(SupabaseConstants.bookingTable)
          .select('*, users!booking_user_id_fkey(*)')
          .inFilter('room_id', roomIds);

      if (status != null) {
        query = query.eq('status', status.name);
      }

      final response = await query.order('created_at', ascending: false);
      return (response as List).mapToModel(BookingModel.fromJson);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to load room bookings.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Failed to load room bookings.', cause: e);
    }
  }

  Future<BookingModel?> getLatestApprovedBookingForRoom(int roomId) async {
    try {
      final response = await _client
          .from(SupabaseConstants.bookingTable)
          .select('*, users!booking_user_id_fkey(*)')
          .eq('room_id', roomId)
          .eq('status', BookingStatus.approved.name)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response == null) return null;
      return BookingModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to load room tenant booking.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Failed to load room tenant booking.', cause: e);
    }
  }

  Future<BookingModel> updateBookingStatus({
    required int bookingId,
    required BookingStatus status,
  }) async {
    try {
      // Room status transitions are handled by DB trigger `handle_booking_status_change`.
      final response = await _client
          .from(SupabaseConstants.bookingTable)
          .update({'status': status.name})
          .eq('booking_id', bookingId)
          .select(_selectWithRelations)
          .single();

      return BookingModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to update booking status.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Failed to update booking status.', cause: e);
    }
  }

  Future<BookingModel> forceCancelBooking({required int bookingId}) async {
    try {
      final response = await _client
          .from(SupabaseConstants.bookingTable)
          .update({'status': BookingStatus.cancelled.name})
          .eq('booking_id', bookingId)
          .inFilter('status', [
            BookingStatus.pending.name,
            BookingStatus.approved.name,
          ])
          .select(_selectWithRelations)
          .maybeSingle();

      if (response == null) {
        throw const ValidationException(
          'This booking is no longer active and cannot be cancelled.',
        );
      }

      return BookingModel.fromJson(response);
    } on AppException {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to force-cancel booking.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException('Failed to force-cancel booking.', cause: e);
    }
  }

  Future<List<PaymentModel>> _getCancellationPayments(
    BookingModel booking,
  ) async {
    try {
      final response = await _client
          .from(SupabaseConstants.paymentTable)
          .select(
            'payment_id, user_id, room_id, amount, due_date, status, paid_date',
          )
          .eq('user_id', booking.userId)
          .eq('room_id', booking.roomId)
          .gte('due_date', Formatters.toDateString(booking.requestDate))
          .neq('status', PaymentStatus.cancelled.name)
          .order('due_date');

      return (response as List).mapToModel(PaymentModel.fromJson);
    } on PostgrestException catch (e) {
      throw ServiceException(
        'Failed to verify booking cancellation eligibility.',
        code: e.code,
        cause: e,
      );
    } catch (e) {
      throw ServiceException(
        'Failed to verify booking cancellation eligibility.',
        cause: e,
      );
    }
  }

  Future<({bool allowed, String? reason})> checkCancellationEligibility(
    BookingModel booking, {
    DateTime? now,
  }) async {
    final payments = await _getCancellationPayments(booking);
    return evaluateCancellationEligibility(booking, payments, now: now);
  }

  static ({bool allowed, String? reason}) evaluateCancellationEligibility(
    BookingModel booking,
    List<PaymentModel> payments, {
    DateTime? now,
  }) {
    // PostgreSQL evaluates the authoritative policy using the UTC calendar
    // date. Use the same calendar date here so the explanation shown in the
    // app does not disagree with the booking update trigger near midnight.
    // An injected local DateTime is treated as a date in tests/callers; only
    // the live clock is converted to UTC.
    final currentDate = now ?? DateTime.now().toUtc();
    final today = DateTime(
      currentDate.year,
      currentDate.month,
      currentDate.day,
    );
    final tenancyStart = DateTime(
      booking.requestDate.year,
      booking.requestDate.month,
      booking.requestDate.day,
    );

    final daysSinceStart = today.difference(tenancyStart).inDays;
    if (daysSinceStart < 30) {
      final firstMonthPayment =
          payments
              .where((payment) => !payment.dueDate.isBefore(tenancyStart))
              .toList()
            ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
      final firstPayment = firstMonthPayment.firstOrNull;
      if (firstPayment?.status != PaymentStatus.paid) {
        return (
          allowed: false,
          reason:
              'Your first-month payment must be settled before you can cancel. Your tenancy commenced on ${Formatters.formatDate(booking.requestDate)}.',
        );
      }

      return (allowed: true, reason: null);
    }

    final lastDayOfMonth = DateTime(today.year, today.month + 1, 0).day;
    final daysRemainingInMonth = lastDayOfMonth - today.day;
    if (daysRemainingInMonth >= 7 && daysRemainingInMonth <= 14) {
      final currentMonthPayments =
          payments
              .where(
                (payment) =>
                    payment.dueDate.year == today.year &&
                    payment.dueDate.month == today.month,
              )
              .toList()
            ..sort((a, b) => b.dueDate.compareTo(a.dueDate));
      final currentMonthPayment = currentMonthPayments.firstOrNull;
      if (currentMonthPayment?.status != PaymentStatus.paid) {
        return (
          allowed: false,
          reason:
              'Your payment for this month must be settled before cancelling during the month-end restriction period ($daysRemainingInMonth days remaining).',
        );
      }
    }

    return (allowed: true, reason: null);
  }

  Future<BookingModel> cancelTenantBooking({
    required BookingModel booking,
  }) async {
    final eligibility = await checkCancellationEligibility(booking);
    if (!eligibility.allowed) {
      throw ValidationException(
        eligibility.reason ??
            'Cancellation is not allowed under current lease policy.',
      );
    }

    return updateBookingStatus(
      bookingId: booking.bookingId,
      status: BookingStatus.cancelled,
    );
  }

  Stream<List<BookingModel>> streamBookingsByUser(int userId) {
    return _client
        .from(SupabaseConstants.bookingTable)
        .stream(primaryKey: ['booking_id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .asyncMap((_) => getBookingsByUser(userId));
  }
}
