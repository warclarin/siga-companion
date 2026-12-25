# SIGA Companion

An unofficial app for keeping track of electric bills across several accounts,
such as a home and a rental. Not made by or affiliated with NONECO.

- See what is owed on all accounts together, and which bills are overdue.
- Add each month's bill, and mark it as paid.
- Open GCash or Maya to pay a bill, with the account number copied for you
  without dashes. You make the payment in the wallet; the app cannot see it.
- Record the kWh on each bill to see how usage changes from month to month.
- Choose light, dark, or the same theme as your phone.

You type in everything yourself. It is stored on your device, and the app
makes no network requests. Your phone's own backup may include it. Without a
backup, uninstalling the app or clearing its data deletes your bills.

The logo is drawn in `lib/core/widgets/app_logo.dart`. After changing it, run
`flutter test tool/generate_icons.dart` to remake the app icons.

See the [design](docs/superpowers/specs/2026-12-25-bill-manager-redesign-design.md)
for scope and decisions, and [docs/plan.md](docs/plan.md) for the history.
