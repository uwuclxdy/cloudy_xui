// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What each platform bridge announces off the live regions in the tree
// holding a CloudyDataTable (or another widget a test names), frame by frame,
// read in the engine's sources: iOS
// (`nodeShouldTriggerAnnouncement`) speaks a node that is new as a live
// region or whose label changed, its label as sent, empty or hidden alike;
// Android (`AccessibilityBridge.updateSemantics`) skips a hidden node and
// sends its event only when the live region's label is non-empty and
// changed, a new node's previous label being none; a node that only turns into
// a live region says nothing there.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Widget;

/// The root of the semantics tree holding [holder], the table by default.
SemanticsNode treeRoot(WidgetTester tester, {Finder? holder}) {
  var n = tester.getSemantics(holder ?? find.byType(CloudyDataTable));
  while (n.parent != null) {
    n = n.parent!;
  }
  return n;
}

/// The root of the semantics tree holding the table.
SemanticsNode tableRoot(WidgetTester tester) => treeRoot(tester);

/// Every live region in the tree holding [holder], the table by default, in
/// tree order.
List<SemanticsNode> liveRegions(WidgetTester tester, {Finder? holder}) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    if (n.flagsCollection.isLiveRegion) out.add(n);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(treeRoot(tester, holder: holder));
  return out;
}

/// Records what each bridge would announce, frame by frame.
class Announcements {
  /// Starts recording from the tree as it stands; [holder] finds a widget
  /// present in every frame read, the table by default.
  // ignore: unnecessary_type_name_in_constructor
  Announcements(this.tester, {this.holder}) {
    frame(record: false);
  }

  /// The tester whose tree is read.
  final WidgetTester tester;

  /// Finds the widget whose tree is read; null finds the table.
  final Finder? holder;
  Map<int, ({bool live, String label})> _last = const {};

  /// What iOS speaks, in order.
  final List<String> ios = [];

  /// What Android sends a live-region event for, in order.
  final List<String> android = [];

  /// Reads the tree as it stands now.
  void frame({bool record = true}) {
    final now = <int, ({bool live, String label})>{};
    void walk(SemanticsNode n) {
      final data = n.getSemanticsData();
      final (:isLiveRegion, :isHidden) = (
        isLiveRegion: data.flagsCollection.isLiveRegion,
        isHidden: data.flagsCollection.isHidden,
      );
      final before = _last[n.id];
      now[n.id] = (live: isLiveRegion, label: data.label);
      if (record && isLiveRegion) {
        final other = before?.label != data.label;
        if (other || !before!.live) ios.add(data.label);
        if (other && !isHidden && data.label.isNotEmpty) {
          android.add(data.label);
        }
      }
      n.visitChildren((c) {
        walk(c);
        return true;
      });
    }

    walk(treeRoot(tester, holder: holder));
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
