// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The parameter lists of the exported constructors the top bar and the
// scaffold build on, as their tear-offs' types read them: a parameter added,
// dropped, retyped or made required on a public constructor, an internal one
// included, reds. An internal hook goes through an `@internal` named
// constructor instead; the scaffold's menu hand-off keeps its constructor
// that way, pinned here.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';

/// [function]'s named parameters as its runtime type prints them, each with
/// its `required` and its type, sorted. The widget-creation tracker adds its
/// own location parameter to every widget constructor in a debug test build;
/// that one is left out.
List<String> _parameters(Function function) {
  final type = function.runtimeType.toString();
  final named = RegExp(r'^\(\{(.*)\}\) => ').firstMatch(type);
  expect(named, isNotNull, reason: 'only named parameters: $type');
  final parameters = <String>[];
  var depth = 0;
  var start = 0;
  final list = named!.group(1)!;
  for (var i = 0; i <= list.length; i++) {
    final char = i < list.length ? list[i] : ',';
    // A function type's arrow is no closing bracket.
    final arrow = char == '>' && i > 0 && list[i - 1] == '=';
    if ('(<{['.contains(char)) depth++;
    if (')>}]'.contains(char) && !arrow) depth--;
    if (char == ',' && depth == 0) {
      final parameter = list.substring(start, i).trim();
      if (!parameter.contains(r'$creationLocation')) {
        parameters.add(parameter);
      }
      start = i + 1;
    }
  }
  return parameters..sort();
}

/// Whether an `@internal` line sits between [declaration]'s doc comment and
/// itself in [source].
bool _internalAbove(String source, String declaration) {
  final index = source.indexOf(declaration);
  if (index < 0) return false;
  for (final line in source.substring(0, index).split('\n').reversed.skip(1)) {
    final trimmed = line.trim();
    if (trimmed.startsWith('///') || trimmed.startsWith('// ignore:')) {
      continue;
    }
    return trimmed == '@internal';
  }
  return false;
}

void main() {
  test('the reading tells an added, a dropped, a retyped and a required '
      'parameter apart', () {
    void listed({
      required String label,
      Map<String, int>? icon,
      void Function(int a, int b)? x,
    }) {}
    void added({
      required String label,
      Map<String, int>? icon,
      void Function(int a, int b)? x,
      int? y,
    }) {}
    void tightened({
      required String label,
      required void Function(int a, int b) x,
      Map<String, int>? icon,
    }) {}
    void retyped({
      required String label,
      String? icon,
      void Function(int a, int b)? x,
    }) {}
    void dropped({required String label, void Function(int a, int b)? x}) {}
    expect(_parameters(listed), [
      '((int, int) => void)? x',
      'Map<String, int>? icon',
      'required String label',
    ]);
    expect(_parameters(added), [
      '((int, int) => void)? x',
      'Map<String, int>? icon',
      'int? y',
      'required String label',
    ]);
    expect(_parameters(tightened), [
      'Map<String, int>? icon',
      'required (int, int) => void x',
      'required String label',
    ]);
    expect(_parameters(retyped), [
      '((int, int) => void)? x',
      'String? icon',
      'required String label',
    ]);
    expect(_parameters(retyped), isNot(_parameters(listed)));
    expect(_parameters(dropped), [
      '((int, int) => void)? x',
      'required String label',
    ]);
    expect(_parameters(CloudyBarItem.new), isNot(_parameters(listed)));
  });

  test('CloudyScaffold takes drawerLabel beside its slots, nothing else', () {
    expect(_parameters(CloudyScaffold.new), [
      'CloudyTabBar? tabBar',
      'CloudyTopBar? topBar',
      'Color? backgroundColor',
      'Key? key',
      'String drawerLabel',
      'Widget? bottomSheet',
      'Widget? drawer',
      'Widget? endDrawer',
      'Widget? floatingActionButton',
      'required Widget body',
    ]);
  });

  test('CloudyTopBar keeps its parameters', () {
    expect(_parameters(CloudyTopBar.new), [
      '(() => void)? onBack',
      'CloudyBarItem? cta',
      'Key? key',
      'List<CloudyBarItem> actions',
      'Object? titleTag',
      'String? spokenMeta',
      'String? subtitle',
      'String? title',
      'Widget? details',
      'Widget? end',
      'Widget? mark',
      'Widget? meta',
      'bool back',
    ]);
  });

  test('CloudyBarItem keeps its parameters', () {
    expect(_parameters(CloudyBarItem.new), [
      '(() => void)? onPressed',
      '((BuildContext) => Widget)? panel',
      'CloudyIcons? icon',
      'FocusNode? focusNode',
      'List<CloudyMenuEntry>? menu',
      'Object? id',
      'required String label',
    ]);
  });

  test('CloudyButton keeps its parameters', () {
    expect(_parameters(CloudyButton.new), [
      '(() => void)? onPressed',
      '((BuildContext) => Widget)? panel',
      'CloudyButtonSize size',
      'CloudyButtonVariant variant',
      'CloudyIcons? icon',
      'FocusNode? focusNode',
      'Key? key',
      'List<CloudyMenuEntry>? menu',
      'Object? id',
      'String? label',
      'String? semanticLabel',
      'bool autofocus',
      'bool loading',
      'bool round',
    ]);
  });

  test("the scaffold's menu hand-off keeps its constructor internal", () {
    const annotated = '''
class CloudyTopBarMenu extends InheritedWidget {
  @internal
  /// Constructs a [CloudyTopBarMenu].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTopBarMenu({required this.item});
}
''';
    expect(
      _internalAbove(annotated, 'const CloudyTopBarMenu({'),
      isTrue,
      reason: 'the scanner reads an annotated constructor',
    );
    const onClass = '''
@internal
/// The menu.
class CloudyTopBarMenu extends InheritedWidget {
  /// Constructs a [CloudyTopBarMenu].
  const CloudyTopBarMenu({required this.item});
}
''';
    expect(
      _internalAbove(onClass, 'const CloudyTopBarMenu({'),
      isFalse,
      reason: 'an annotation above the class is not the constructor',
    );
    expect(
      _internalAbove(
        File('lib/src/top_bar.dart').readAsStringSync(),
        'const CloudyTopBarMenu({',
      ),
      isTrue,
    );
  });
}
