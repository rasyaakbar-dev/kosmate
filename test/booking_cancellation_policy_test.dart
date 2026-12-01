import 'package:flutter_test/flutter_test.dart';
import 'package:kosmate/models/booking_model.dart';
import 'package:kosmate/models/payment_model.dart';
import 'package:kosmate/services/booking_service.dart';

void main() {
  final booking = BookingModel(
    bookingId: 1,
    userId: 2,
    roomId: 3,
    requestDate: DateTime(2026, 3, 1),
    status: BookingStatus.approved,
  );

  PaymentModel payment({
    required DateTime dueDate,
    required PaymentStatus status,
  }) {
    return PaymentModel(
      paymentId: 1,
      userId: booking.userId,
      roomId: booking.roomId,
      amount: 100,
      dueDate: dueDate,
      status: status,
    );
  }

  test('first-month cancellation requires the first invoice to be paid', () {
    final pendingResult = BookingService.evaluateCancellationEligibility(
      booking,
      [payment(dueDate: DateTime(2026, 3, 8), status: PaymentStatus.pending)],
      now: DateTime(2026, 3, 20),
    );
    final paidResult = BookingService.evaluateCancellationEligibility(booking, [
      payment(dueDate: DateTime(2026, 3, 8), status: PaymentStatus.paid),
    ], now: DateTime(2026, 3, 20));
    final unpaidFirstInvoiceResult =
        BookingService.evaluateCancellationEligibility(booking, [
          payment(dueDate: DateTime(2026, 3, 8), status: PaymentStatus.pending),
          payment(dueDate: DateTime(2026, 3, 31), status: PaymentStatus.paid),
        ], now: DateTime(2026, 3, 20));

    expect(pendingResult.allowed, isFalse);
    expect(paidResult.allowed, isTrue);
    expect(unpaidFirstInvoiceResult.allowed, isFalse);
  });

  test(
    'month-end cancellation after the first month requires paid invoice',
    () {
      final laterBooking = booking.copyWith(requestDate: DateTime(2026, 1, 1));
      final pendingResult = BookingService.evaluateCancellationEligibility(
        laterBooking,
        [payment(dueDate: DateTime(2026, 4, 5), status: PaymentStatus.pending)],
        now: DateTime(2026, 4, 20),
      );
      final paidResult = BookingService.evaluateCancellationEligibility(
        laterBooking,
        [payment(dueDate: DateTime(2026, 4, 5), status: PaymentStatus.paid)],
        now: DateTime(2026, 4, 20),
      );

      expect(pendingResult.allowed, isFalse);
      expect(paidResult.allowed, isTrue);
    },
  );

  test('outside the month-end restriction, payment status does not block', () {
    final laterBooking = booking.copyWith(requestDate: DateTime(2026, 1, 1));

    final result = BookingService.evaluateCancellationEligibility(
      laterBooking,
      const [],
      now: DateTime(2026, 4, 10),
    );

    expect(result.allowed, isTrue);
  });

  test('first-month rule ends exactly 30 days after the request date', () {
    final day29 = BookingService.evaluateCancellationEligibility(
      booking,
      const [],
      now: DateTime(2026, 3, 30),
    );
    final day30 = BookingService.evaluateCancellationEligibility(
      booking,
      const [],
      now: DateTime(2026, 3, 31),
    );

    expect(day29.allowed, isFalse);
    expect(day30.allowed, isTrue);
  });

  test('month-end restriction includes 14 remaining days, excludes 6', () {
    final laterBooking = booking.copyWith(requestDate: DateTime(2026, 1, 1));
    final atFourteenDays = BookingService.evaluateCancellationEligibility(
      laterBooking,
      const [],
      now: DateTime(2026, 4, 16),
    );
    final atSixDays = BookingService.evaluateCancellationEligibility(
      laterBooking,
      const [],
      now: DateTime(2026, 4, 24),
    );

    expect(atFourteenDays.allowed, isFalse);
    expect(atSixDays.allowed, isTrue);
  });
}
