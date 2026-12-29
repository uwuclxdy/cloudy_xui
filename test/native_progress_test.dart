// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native progress bar and spinner: on iOS with Liquid Glass,
// CloudyProgress is Apple's UIProgressView with the theme's accent fill on
// Apple's own track, and the standalone CloudySpinner is Apple's medium
// UIActivityIndicatorView tinted the accent; both ride a `cloudy_xui/control`
// platform view, sized as UIKit measured them at launch. Everywhere else, and
// for the busy button's dots, they stay the package's own.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

/// The probe's reply on an iOS 27 simulator that measured both kinds at
/// launch: UIActivityIndicatorView's `.medium` intrinsic size, and
/// UIProgressView's height with no intrinsic width (measured on an iPhone 18
/// Pro simulator).
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'spinner': {'width': 20.0, 'height': 20.0},
    'progress': {'width': null, 'height': 4.0},
  },
};

final Finder _track = find.byKey(const ValueKey('cloudyProgressTrack'));

final Finder _dots = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is CloudyDotsPainter,
);

final Finder _views = find.byWidgetPredicate(
  (w) => w is UiKitView && w.viewType == _control,
);

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) {
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    home: Center(child: child),
  );
}

int _created(GlassNative native) => native.viewCalls
    .where(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
    )
    .length;

GlassNative _native(WidgetTester tester) => GlassNative(tester)
  ..support = Map.of(_measured)
  ..install();

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('CloudyProgress', () {
    Widget bar(double value, {Brightness brightness = Brightness.dark}) => _app(
      SizedBox(
        width: 300,
        child: CloudyProgress(value: value, semanticLabel: 'Uploading'),
      ),
      brightness: brightness,
    );

    testWidgets(
      "iOS with Liquid Glass: Apple's progress view, fed the value and the "
      "accent fill, the label on the view's own node",
      (tester) async {
        final semantics = tester.ensureSemantics();
        final native = _native(tester);
        await tester.pumpWidget(bar(0.4));
        await tester.pumpAndSettle();
        expect(_created(native), 1);
        final params = native.bar(_control);
        expect(params, containsPair('kind', 'progress'));
        expect(params, containsPair('value', 0.4));
        expect(find.semantics.byLabel('Uploading'), findsOne);
        expect(params, containsPair('tint', cloudyMocha.accent.toARGB32()));
        expect(_track, findsNothing);
        semantics.dispose();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('it fills the width it is given at the height UIKit measured', (
      tester,
    ) async {
      _native(tester);
      await tester.pumpWidget(bar(0.4));
      await tester.pumpAndSettle();
      expect(tester.getSize(_views), const Size(300, 4));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'a value outside 0..1 reaches native clamped, as the drawn bar draws it',
      (tester) async {
        final native = _native(tester);
        await tester.pumpWidget(bar(1.5));
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('value', 1.0));
        await tester.pumpWidget(bar(-0.25));
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('value', 0.0));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'a new value and a theme switch reach the live view, never a new one',
      (tester) async {
        final native = _native(tester);
        await tester.pumpWidget(bar(0.4));
        await tester.pumpAndSettle();
        await tester.pumpWidget(bar(0.9));
        await tester.pumpAndSettle();
        expect(native.bar(_control), containsPair('value', 0.9));
        await tester.pumpWidget(bar(0.9, brightness: Brightness.light));
        await tester.pumpAndSettle();
        expect(
          native.bar(_control),
          containsPair('tint', cloudyLatte.accent.toARGB32()),
        );
        expect(_created(native), 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('Reduce Transparency on keeps the native bar', (tester) async {
      final native = GlassNative(tester)
        ..support = {..._measured, 'reduceTransparency': true}
        ..install();
      await tester.pumpWidget(bar(0.4));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      expect(_track, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('iOS without Liquid Glass keeps the drawn bar', (tester) async {
      final native = GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(bar(0.4));
      await tester.pumpAndSettle();
      expect(_created(native), 0);
      expect(_track, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('every other platform keeps the drawn bar', (tester) async {
      final native = _native(tester);
      await tester.pumpWidget(bar(0.4));
      await tester.pumpAndSettle();
      expect(_created(native), 0);
      expect(_views, findsNothing);
      expect(_track, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('CloudySpinner', () {
    Widget spinner({
      CloudySpinnerVariant variant = CloudySpinnerVariant.standalone,
      Color? color,
      Brightness brightness = Brightness.dark,
      bool reduceMotion = false,
    }) => _app(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: CloudySpinner(
          variant: variant,
          color: color,
          semanticLabel: 'Loading results',
        ),
      ),
      brightness: brightness,
    );

    // Apple turns a native spinner and the drawn dots never rest: pump a fixed
    // span.
    Future<void> mount(WidgetTester tester, Widget app) async {
      await tester.pumpWidget(app);
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets(
      "iOS with Liquid Glass: Apple's medium spinner, tinted the accent, the "
      "label on the view's own node",
      (tester) async {
        final semantics = tester.ensureSemantics();
        final native = _native(tester);
        await mount(tester, spinner());
        expect(_created(native), 1);
        final params = native.bar(_control);
        expect(params, containsPair('kind', 'spinner'));
        expect(find.semantics.byLabel('Loading results'), findsOne);
        expect(params, containsPair('tint', cloudyMocha.accent.toARGB32()));
        expect(_dots, findsNothing);
        semantics.dispose();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('it lays out at the size UIKit measured', (tester) async {
      _native(tester);
      await mount(tester, spinner());
      expect(tester.getSize(_views), const Size(20, 20));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a host's colour tints Apple's spinner in the accent's place", (
      tester,
    ) async {
      final native = _native(tester);
      const host = Color(0xFF123456);
      await mount(tester, spinner(color: host));
      expect(native.bar(_control), containsPair('tint', host.toARGB32()));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // Apple's spinner dims its lead spoke to 2.94:1 on the light page between
    // frames at the accent, so light takes the palette's deeper sapphire.
    testWidgets(
      'a switch to light reaches the live view with the deeper sapphire, '
      'never a new view',
      (tester) async {
        final native = _native(tester);
        await mount(tester, spinner());
        await mount(tester, spinner(brightness: Brightness.light));
        expect(
          native.bar(_control),
          containsPair('tint', cloudyLatte.accentHover.toARGB32()),
        );
        expect(_created(native), 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets("a host's colour still wins in light", (tester) async {
      final native = _native(tester);
      const host = Color(0xFF123456);
      await mount(tester, spinner(color: host, brightness: Brightness.light));
      expect(native.bar(_control), containsPair('tint', host.toARGB32()));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      "reduced motion keeps Apple's spinner, which turns as Apple's does",
      (tester) async {
        final native = _native(tester);
        await mount(tester, spinner(reduceMotion: true));
        expect(_created(native), 1);
        expect(_dots, findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets("the busy button's dots stay drawn on iOS with Liquid Glass", (
      tester,
    ) async {
      final native = _native(tester);
      await mount(tester, spinner(variant: CloudySpinnerVariant.button));
      expect(_created(native), 0);
      expect(_dots, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('iOS without Liquid Glass keeps the drawn dots', (
      tester,
    ) async {
      final native = GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await mount(tester, spinner());
      expect(_created(native), 0);
      expect(_dots, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('every other platform keeps the drawn dots', (tester) async {
      final native = _native(tester);
      await mount(tester, spinner());
      expect(_created(native), 0);
      expect(_views, findsNothing);
      expect(_dots, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
