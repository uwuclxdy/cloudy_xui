// What each platform bridge announces off a CloudyDataTable's live regions,
// frame by frame, read in the engine's sources: iOS
// (`nodeShouldTriggerAnnouncement`) speaks a node that is new as a live
// region or whose label changed, its label as sent, empty or hidden alike;
// Android (`AccessibilityBridge.updateSemantics`) skips a hidden node and
// sends its event only when the live region's label is non-empty and
// changed, a new node's previous label being none.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Widget;

/// The root of the semantics tree holding the table.
SemanticsNode tableRoot(WidgetTester tester) {
  var n = tester.getSemantics(find.byType(CloudyDataTable));
  while (n.parent != null) {
    n = n.parent!;
  }
  return n;
}

/// Every live region in the tree, in tree order.
List<SemanticsNode> liveRegions(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    if (n.flagsCollection.isLiveRegion) out.add(n);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(tableRoot(tester));
  return out;
}

/// Records what each bridge would announce, frame by frame.
class Announcements {
  /// Starts recording from the tree as it stands.
  // ignore: unnecessary_type_name_in_constructor
  Announcements(this.tester) {
    frame(record: false);
  }

  /// The tester whose tree is read.
  final WidgetTester tester;
  Map<int, String> _last = const {};

  /// What iOS speaks, in order.
  final List<String> ios = [];

  /// What Android sends a live-region event for, in order.
  final List<String> android = [];

  /// Reads the tree as it stands now.
  void frame({bool record = true}) {
    final now = <int, String>{};
    for (final n in liveRegions(tester)) {
      final data = n.getSemanticsData();
      now[n.id] = data.label;
      final before = _last[n.id];
      if (!record || before == data.label) continue;
      ios.add(data.label);
      if (!data.flagsCollection.isHidden && data.label.isNotEmpty) {
        android.add(data.label);
      }
    }
    _last = now;
  }

  /// Pumps [frames] frames of [step] each, reading every one.
  Future<void> pump({
    int frames = 40,
    Duration step = const Duration(milliseconds: 16),
  }) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(step);
      frame();
    }
  }

  /// Pumps [app] and the frames after it, reading every one.
  Future<void> show(Widget app) async {
    await tester.pumpWidget(app);
    frame();
    await pump();
  }

  /// Both bridges heard exactly [labels]; each heard entry contains its
  /// counterpart.
  void expectHeard(List<String> labels) {
    for (final (name, heard) in [('ios', ios), ('android', android)]) {
      expect(heard, hasLength(labels.length), reason: '$name: $heard');
      for (final (i, label) in labels.indexed) {
        expect(heard[i], contains(label), reason: '$name: $heard');
      }
    }
  }
}
