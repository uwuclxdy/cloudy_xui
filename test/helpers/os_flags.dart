import 'package:flutter_test/flutter_test.dart';

/// Turns the OS's remove-animations flag on for the rest of [tester]'s test,
/// as Android's "remove animations" does. Beside the reduced-motion branch a
/// `MediaQuery` override already drives, the framework then runs every normal
/// `AnimationController`'s `forward`, `reverse`, `animateTo` and `animateBack`
/// at 5% of its duration, which a `MediaQuery` override alone never shows.
void osRemoveAnimations(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}
