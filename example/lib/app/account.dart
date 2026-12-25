// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The accounts the agent works on, and which one it uses.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';

import 'package:flutter/foundation.dart';

/// One limit of an account.
typedef Limit = ({String name, double used, String back});

/// An account with its limits.
@immutable
class Account {
  /// Constructs the account.
  const Account(this.name, this.mail, this.plan, this.limits);

  /// Its name.
  final String name;

  /// Whose it is.
  final String mail;

  /// What it pays for.
  final String plan;

  /// How much of it is used, the shortest limit first.
  final List<Limit> limits;

  /// The limit that ends first.
  double get used =>
      limits.fold(0, (most, limit) => limit.used > most ? limit.used : most);
}

/// All of them, one in use.
class Accounts extends ChangeNotifier {
  /// The accounts, in the order they stand in.
  final List<Account> all = const [
    Account('work', 'mira@holt-lamps.example', 'Max', [
      (name: '5 hours', used: 0.62, back: 'in 2 h 10 min'),
      (name: '7 days', used: 0.38, back: 'on Friday'),
    ]),
    Account('spare', 'shop@holt-lamps.example', 'Pro', [
      (name: '5 hours', used: 0.08, back: 'in 4 h'),
      (name: '7 days', used: 0.21, back: 'on Sunday'),
    ]),
    Account('home', 'mira@example.net', 'Pro', [
      (name: '5 hours', used: 0.94, back: 'in 25 min'),
      (name: '7 days', used: 0.71, back: 'tomorrow'),
    ]),
  ];

  int _inUse = 0;
  int? _next;
  Timer? _switch;

  /// The one in use.
  Account get inUse => all[_inUse];

  /// The limits of the account [name].
  List<Limit> of(String name) =>
      all.firstWhere((account) => account.name == name).limits;

  /// The one it is switching to; null when it is not.
  Account? get next => switch (_next) {
    final next? => all[next],
    null => null,
  };

  /// Switches to [account], which takes the computer a moment.
  void use(Account account) {
    final to = all.indexOf(account);
    if (to == _inUse || _next != null) return;
    _next = to;
    notifyListeners();
    _switch = Timer(const Duration(milliseconds: 1500), () {
      _inUse = to;
      _next = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _switch?.cancel();
    super.dispose();
  }
}
