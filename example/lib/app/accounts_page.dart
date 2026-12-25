// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The accounts: the one in use with its limits, the others one tap away, and a
// page for each.
//
// PLACEHOLDER(copy): every word in this file.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/account.dart';
import 'package:material_ui/material_ui.dart';

CloudyMeterVariant _level(double used) => switch (used) {
  >= 1 => CloudyMeterVariant.over,
  > 0.9 => CloudyMeterVariant.warn,
  _ => CloudyMeterVariant.normal,
};

String _percent(double used) => '${(used * 100).round()}%';

/// The tab with all accounts.
class AccountsPage extends StatelessWidget {
  /// Constructs the page.
  const AccountsPage(this.accounts, {super.key});

  /// The accounts.
  final Accounts accounts;

  void _open(BuildContext context, Account account) => unawaited(
    Navigator.push(
      context,
      CloudyPageRoute<void>(
        from: account,
        builder: (_) => AccountPage(account, accounts: accounts),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: const CloudyTopBar(title: 'Accounts'),
    body: (context, padding) => ListenableBuilder(
      listenable: accounts,
      builder: (context, _) => ListView(
        padding: padding,
        children: [
          _InUse(
            accounts.inUse,
            next: accounts.next,
            onPressed: () => _open(context, accounts.inUse),
          ),
          const SizedBox(height: CloudySpace.between),
          CloudyGroup(
            'All accounts',
            leading: const CloudyIcon(CloudyIcons.user),
            value: '${accounts.all.length}',
            children: [
              for (final account in accounts.all)
                CloudyRow(
                  account.name,
                  key: ValueKey(account),
                  id: account,
                  note: account.mail,
                  value: account == accounts.inUse
                      ? 'In use'
                      : '${_percent(account.used)} used',
                  opens: true,
                  onPressed: () => _open(context, account),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The account in use, with how much of it is left.
class _InUse extends StatelessWidget {
  const _InUse(this.account, {required this.next, required this.onPressed});

  final Account account;
  final Account? next;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => CloudyCard(
    onTap: onPressed,
    semanticLabel: '${account.name}, in use',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: CloudySpace.inset,
      children: [
        Row(
          spacing: CloudySpace.beside,
          children: [
            // His face goes round when another account takes over.
            CloudyCaret(
              size: 24,
              rests: true,
              turns: account,
              fallback: const CloudyIcon(CloudyIcons.user),
            ),
            Expanded(
              child: CloudyCardTitle(
                account.name,
                note: switch (next) {
                  final next? => 'Switching to ${next.name}',
                  null => account.mail,
                },
                pills: [CloudyTag(account.plan)],
              ),
            ),
          ],
        ),
        for (final (:name, :used, :back) in account.limits)
          CloudyMeter(
            label: name,
            value: used,
            valueText: _percent(used),
            variant: _level(used),
            note: 'Back $back',
          ),
      ],
    ),
  );
}

/// One account and what can be done with it.
class AccountPage extends StatelessWidget {
  /// Constructs the page.
  const AccountPage(this.account, {required this.accounts, super.key});

  /// The account.
  final Account account;

  /// All of them.
  final Accounts accounts;

  @override
  Widget build(BuildContext context) => CloudyScreen(
    head: ListenableBuilder(
      listenable: accounts,
      builder: (context, _) => CloudyTopBar(
        title: account.name,
        facts: Text(account.mail),
        spokenFacts: account.mail,
        end: accounts.inUse == account
            ? const CloudyTag('In use', variant: CloudyTagVariant.success)
            : null,
        onBack: () => Navigator.maybePop(context),
      ),
    ),
    body: (context, padding) => ListenableBuilder(
      listenable: accounts,
      builder: (context, _) {
        final inUse = accounts.inUse == account;
        final switching = accounts.next == account;
        return ListView(
          padding: padding,
          children: [
            CloudyGroup(
              'Limits',
              leading: const CloudyIcon(CloudyIcons.chart),
              children: [
                for (final (:name, :used, :back) in account.limits)
                  CloudyBlockRow(
                    child: CloudyMeter(
                      label: name,
                      value: used,
                      valueText: _percent(used),
                      variant: _level(used),
                      note: 'Back $back',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: CloudySpace.between),
            CloudyInfoTable(
              rows: [
                CloudyInfoRow.text(key: 'Plan', text: account.plan),
                CloudyInfoRow.text(
                  key: 'Sessions',
                  text: inUse ? '3 at work' : 'None',
                ),
              ],
            ),
            const SizedBox(height: CloudySpace.between),
            // The one in use says so in its head: nothing is left to press.
            CloudyFold(
              open: !inUse,
              child: CloudyButton(
                label: 'Use this account',
                variant: CloudyButtonVariant.fill,
                size: CloudyButtonSize.lg,
                loading: switching,
                onPressed: () => accounts.use(account),
              ),
            ),
          ],
        );
      },
    ),
  );
}
