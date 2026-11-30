import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosmate/core/widgets/kosmate_components.dart';

void main() {
  testWidgets('primary button avoids overflow in narrow layouts', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 122.5,
              child: KosMateButton.primary(
                label: 'Create Payment',
                icon: Icons.save_outlined,
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
