import 'package:co_bdd/src/driver/patrol_test_driver.dart';
import 'package:co_bdd/src/driver/test_driver.dart';
import 'package:co_bdd/src/driver/widget_test_driver.dart';

/// Usage: I press the system back button
///
/// Dispatches system back in widget tests and presses it on Android in Patrol.
Future<void> iPressTheSystemBackButton(TestDriver driver) async {
  if (driver is! WidgetTestDriver && driver is! PatrolTestDriver) {
    throw UnsupportedError(
      '${driver.runtimeType} does not support the system back step',
    );
  }
  await driver.pressBack();
  await driver.settle();
}
