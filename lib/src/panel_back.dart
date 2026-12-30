// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Android back with a drawn panel open (the menu, the select's panel, a bar's
// details) closes the panel and leaves its page. The panels mount through an
// OverlayPortal, no route of their own, so an open panel holds a local history
// entry on the route it sits on, as Material's drawer does: the navigator pops
// that entry before the page, and the route refuses its page-pop gesture
// preview while it is held, so a committed gesture reaches the navigator as a
// back button press.
//
// The entry takes every pop of the route, an app's own included, so the claim
// goes wherever a pop can come from something other than back: each close
// the panel starts gives it up before the app hears the close; a screen
// reader's action on a node outside the panel gives it up before the action
// runs, and closes the panel as a press outside does once the action has
// run; a checkbox row lets go for the length of its
// toggle; and a route pushed over the page (a dialog, a page) takes it off
// until the page is on top again. Left with the panel: any other pop of the
// route (a timer's, a stream's, a toggle's after an await) closes the panel
// instead, and a PopScope or WillPopScope veto outranks the entry
// (ModalRoute.popDisposition reads them first), so a guarded page hears back
// while the panel stays open.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/glass.dart' show cloudyRunAppCallback;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// An open drawn panel's claim on Android back. [hold] it when the panel
/// opens, [release] it on every close the panel starts, before the app hears
/// the close, and [sync] it from the panel's `didChangeDependencies`, where a
/// route pushed over the page or popped off it shows. Wrap the panel, and the
/// control that opens it, in [inside]. A back, or a screen reader's action
/// outside those, takes the claim and runs the close the panel was built
/// with. Only an Android device holds it. Internal.
final class CloudyPanelBack {
  /// Constructs an unheld claim; a back runs the close given here, the
  /// panel's own close for a press outside it, with its exit motion.
  // ignore: unnecessary_type_name_in_constructor
  CloudyPanelBack(this._close);

  final VoidCallback _close;

  // The claims held now, so a page's drawer strip can leave the back to the
  // panel instead of reading its route's local history, which Material's
  // drawer also writes while its edge drag moves.
  static final Set<CloudyPanelBack> _claims = {};

  /// Whether an open panel holds the back on [route] now: a page's edge strip
  /// under it leaves the swipe to the panel. Internal.
  static bool claimsBackOn(ModalRoute<Object?> route) {
    for (final panel in _claims) {
      if (panel._held?.route == route) return true;
    }
    return false;
  }

  // The open panel's context, while it wants the claim.
  BuildContext? _panel;
  // Set while the claim lets go for one event.
  bool _waiting = false;
  ({LocalHistoryEntry entry, ModalRoute<Object?> route})? _held;
  // The first route the engine's back handoff is re-sent from.
  ModalRoute<Object?>? _handoff;
  final _HandoffPoke _poke = _HandoffPoke();
  bool _listening = false;
  // Tags the topmost semantics nodes of what [inside] wraps; the framework
  // keeps tags to itself, so the platform's tree is unchanged. One per panel:
  // a tag compares by identity, and two panels open at once each keep their
  // own inside.
  late final SemanticsTag _inside = SemanticsTag(
    'CloudyPanelBack#${identityHashCode(this)}',
  );

  /// Marks [child] as the panel's own for a screen reader's actions, while
  /// [active].
  Widget inside(Widget child, {bool active = true}) =>
      _InsideMark(tag: active ? _inside : null, child: child);

  /// Told each time something that is no route of its own opens over a page: a
  /// drawn panel, or Apple's menu or alert. A secret there hides.
  static final ValueNotifier<int> opened = ValueNotifier(0);

  /// Claims back for the panel open at [context], until [release] or a back.
  void hold(BuildContext context) {
    opened.value++;
    _panel = context;
    if (!_listening && defaultTargetPlatform == TargetPlatform.android) {
      _listening = true;
      SemanticsBinding.instance.addSemanticsActionListener(_onReaderAction);
    }
    _sync();
  }

  /// Gives the claim up: back pops the page again.
  void release() {
    if (_listening) {
      _listening = false;
      SemanticsBinding.instance.removeSemanticsActionListener(_onReaderAction);
    }
    _panel = null;
    _sync();
  }

  /// Takes the claim off a route that is no longer on top, and back onto it
  /// once it is again.
  void sync() => _sync();

  /// Gives the claim up while the event that called it runs, so a pop it
  /// sends leaves the page; it comes back once the event's own code has run
  /// if the panel is still open on the route on top.
  void letGo() {
    if (_panel == null || _waiting) return;
    _waiting = true;
    _sync();
    scheduleMicrotask(() {
      _waiting = false;
      _sync();
    });
  }

  // The binding hears a screen reader's action before the node runs it. One
  // on a node outside the panel is a press outside: the claim goes before the
  // node's own handler, which may pop the page now or after an await, and the
  // panel's close runs once the handler has returned. An app merge above the
  // anchor makes one node of it that the inside mark cannot reach, and a tap
  // there runs the anchor's own toggle: closing after it leaves the menu
  // shut, where closing first would have the toggle open it again. With no
  // claim held (a route covers the page), the covered panel stays as it is,
  // as it does under a finger's tap on that route. Moving the reader's focus
  // or bringing a node on screen presses nothing; an action inside the panel
  // is the panel's own.
  void _onReaderAction(ui.SemanticsActionEvent event) {
    final context = _panel;
    final type = event.type;
    if (context == null ||
        _held == null ||
        type == ui.SemanticsAction.didGainAccessibilityFocus ||
        type == ui.SemanticsAction.didLoseAccessibilityFocus ||
        type == ui.SemanticsAction.showOnScreen ||
        type == ui.SemanticsAction.focus) {
      return;
    }
    if (!outside(event)) return;
    release();
    scheduleMicrotask(() {
      if (!context.mounted) return;
      cloudyRunAppCallback(
        "while closing a panel on a screen reader's action outside it",
        _close,
      );
    });
  }

  /// Whether [event] is a screen reader's action on a node outside what
  /// [inside] wraps.
  bool outside(ui.SemanticsActionEvent event) {
    final node = _nodeOf(event);
    return node != null && !_isInside(node);
  }

  // The node the action names, in the view it names; null for one gone.
  static SemanticsNode? _nodeOf(ui.SemanticsActionEvent event) {
    for (final view in RendererBinding.instance.renderViews) {
      if (view.flutterView.viewId != event.viewId) continue;
      final root = view.owner?.semanticsOwner?.rootSemanticsNode;
      return root == null ? null : _find(root, event.nodeId);
    }
    return null;
  }

  static SemanticsNode? _find(SemanticsNode node, int id) {
    if (node.id == id) return node;
    SemanticsNode? found;
    node.visitChildren((child) {
      found = _find(child, id);
      return found == null;
    });
    return found;
  }

  // Whether [node] sits under what [inside] wraps: the tag marks the topmost
  // nodes there, so the answer does not hang on where the node is drawn.
  bool _isInside(SemanticsNode node) {
    for (SemanticsNode? at = node; at != null; at = at.parent) {
      if (at.tags?.contains(_inside) ?? false) return true;
    }
    return false;
  }

  // The route the claim belongs on now, or null.
  ModalRoute<Object?>? get _target {
    final context = _panel;
    // The back this answers comes from the device, as the engine's own back
    // handoff (SystemNavigator.setFrameworkHandlesBack) does; the theme's
    // platform picks the page transitions, not where back comes from.
    if (context == null ||
        _waiting ||
        !context.mounted ||
        defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    final route = ModalRoute.of(context);
    return route != null && route.isCurrent ? route : null;
  }

  void _sync() {
    final target = _target;
    final held = _held;
    // A panel moved to another route takes its claim along.
    if (held != null && held.route != target) {
      _held = null;
      held.entry.remove();
    }
    if (target != null && _held == null) {
      final entry = LocalHistoryEntry(
        // The panel is no page of the route: an app bar keeps its own button.
        impliesAppBarDismissal: false,
        onRemove: _onRemoved,
      );
      _held = (entry: entry, route: target);
      target.addLocalHistoryEntry(entry);
    }
    if (_held == null) {
      _claims.remove(this);
    } else {
      _claims.add(this);
    }
    // A letting-go event keeps the engine's handoff as it was: the claim is
    // back before the frame, or the route's pop re-sends it anyway.
    if (_waiting) return;
    final handoff = _held != null && target!.isFirst ? target : null;
    if (handoff == _handoff) return;
    // The navigator re-sends whether the framework takes back only when its
    // route list changes, and an entry changes none of it: on a first route
    // the engine would keep Android's back past an open panel, or keep the
    // framework's after it closes. Adding and removing a pop entry has the
    // route re-send it from its own state, the deprecated WillPopScope
    // callbacks included.
    _handoff?.unregisterPopEntry(_poke);
    _handoff = handoff;
    handoff?.registerPopEntry(_poke);
  }

  void _onRemoved() {
    final context = _panel;
    // A claim the panel took off removes its own entry with nothing to run.
    if (_held == null || context == null) return;
    _held = null;
    _claims.remove(this);
    // A back removes the entry inside the navigator's pop, which is locked
    // and reads the route as leaving until it returns: the release (and the
    // engine's handoff it re-sends), the close and the app's answer run
    // after.
    scheduleMicrotask(() {
      release();
      if (!context.mounted) return;
      cloudyRunAppCallback('while closing a panel on Android back', _close);
    });
  }
}

/// A pop entry that vetoes nothing: registering it has the route re-send
/// whether the framework takes back.
final class _HandoffPoke extends PopEntry<Object?> {
  @override
  ValueListenable<bool> get canPopNotifier =>
      const AlwaysStoppedAnimation<bool>(true);
}

/// Tags the semantics nodes its child makes with [tag], or none when null.
class _InsideMark extends SingleChildRenderObjectWidget {
  /// Constructs the mark.
  // ignore: unnecessary_type_name_in_constructor
  const _InsideMark({required this.tag, required super.child});

  final SemanticsTag? tag;

  @override
  _RenderInsideMark createRenderObject(BuildContext context) =>
      _RenderInsideMark(tag);

  @override
  void updateRenderObject(BuildContext context, _RenderInsideMark mark) =>
      mark.tag = tag;
}

class _RenderInsideMark extends RenderProxyBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderInsideMark(this._tag);

  SemanticsTag? _tag;
  SemanticsTag? get tag => _tag;
  set tag(SemanticsTag? value) {
    if (value == _tag) return;
    _tag = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final tag = _tag;
    if (tag != null) config.addTagForChildren(tag);
  }
}
