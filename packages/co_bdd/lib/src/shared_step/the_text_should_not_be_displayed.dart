import 'package:co_bdd/src/driver/test_driver.dart';
import 'package:co_bdd/src/driver/widget_tester_of.dart';
import 'package:flutter_test/flutter_test.dart';

/// Usage: the {'text'} text should not be displayed
///
/// Checks for the absence of an exact match using Flutter's default text finder.
Future<void> theTextShouldNotBeDisplayed(TestDriver driver, String text) async {
  final tester = widgetTesterOf(driver);
  expect(
    tester.any(find.text(text)),
    isFalse,
    reason: 'Expected no widget with the exact text "$text"',
  );
}
