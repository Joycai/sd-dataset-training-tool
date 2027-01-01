import 'package:flutter_test/flutter_test.dart';

/// Wait for real I/O and render each update until [isReady] is observable.
///
/// Call inside [WidgetTester.runAsync], alongside the action that starts the
/// I/O. Outside that scope the test clock is virtual, so a delayed Future
/// cannot drive this loop. Use ordinary pump methods for virtual-time work.
Future<void> pumpUntilReal(
  WidgetTester tester,
  bool Function() isReady, {
  required String reason,
  Duration timeout = const Duration(seconds: 10),
}) async {
  final clock = Stopwatch()..start();
  while (true) {
    await tester.pump();
    if (isReady()) return;
    if (clock.elapsed >= timeout) {
      fail('Timed out after $timeout waiting for $reason');
    }
    // Yield to the real event loop. This is a polling interval, not a
    // deadline for the operation or a substitute for its completion signal.
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
