<p align="center">
  <img src="ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png" width="112" alt="SIGA Companion logo: an electric bill on a gold square">
</p>

<h1 align="center">SIGA Companion</h1>

<p align="center"><b>All your electric bills, for every house, in one place.</b></p>

<p align="center">
  <a href="https://github.com/warclarin/siga-companion/releases/latest/download/siga-companion.apk"><b>Download for Android</b></a>
  &nbsp;·&nbsp; Android 7.0 or newer &nbsp;·&nbsp;
  <a href="https://github.com/warclarin/siga-companion/releases">All versions</a>
</p>

<p align="center">
  <img src="docs/screenshots/home.png" width="250" alt="Home: the total unpaid on two accounts, with one bill overdue">
  <img src="docs/screenshots/bills.png" width="250" alt="Bills: one unpaid bill with Mark as paid and Pay bill buttons, above the paid bills">
  <img src="docs/screenshots/usage.png" width="250" alt="Usage: a guess of the next bill, and a column for each month's kWh with the average across them">
</p>

One bill for home. One for the rental. Maybe one for your parents' house. SIGA
Companion shows what you owe on all of them, what is late, and whether you are
using more electricity than last month.

## The life of a bill

**It is read.** Set the day your meter is usually read, and get a reminder on that
day. If the month ends without a bill, the app reminds you to add it.

**It arrives.** Tap *Scan bill* and take a photo of it, then check what the app
filled in. Or type in the month and the amount yourself. The due date, the kWh
and a note are optional.

**It's due.** Home adds up what you owe across all your accounts and points out
what is overdue. You get a reminder 3 days before a bill is due, and on the day.

**You pay it.** Tap *Pay bill*. The app copies your account number and opens
GCash or Maya. You pay there, then come back and mark the bill as paid. You can
keep a photo of the receipt with it.

**You compare it.** Add the kWh, and each month becomes a column on a chart with
a rough cost per kWh. A big jump gets a warning. The Year tab adds up each year
and compares its months with the year before, and Year overview on Home does the
same for all your accounts together. After 3 bills you also get a rough guess of
the next one.

## Make it yours

- **Icon or photo.** Give each account its own icon, or a photo of the house. Open
  the menu beside an account and tap **Edit**.
- **Widget.** Put what you owe and what is due next on your phone's home screen.
  Hold an empty spot there, tap **Widgets**, and look for SIGA Companion.
- **Filipino.** Switch in **Settings → Language / Wika**.
- **Share a bill.** Send a bill as a picture, for example to a tenant. Your account
  number is left out unless you turn it on.

## Reminders

<p align="center">
  <img src="docs/screenshots/reminder-home.png" width="250" alt="Home: a note that Home, Rental and Store have no January bill yet, with Hide and Add Jan bill buttons">
  &nbsp;&nbsp;
  <img src="docs/screenshots/reminder-settings.png" width="250" alt="Settings: switches for the due date, reading day and missing bill reminders, all turned on">
</p>

| Reminder | When it comes |
|---|---|
| Due dates | 3 days before a bill is due, and on the day |
| Reading day | On the day you set for that account |
| Missing bill | On the last day of the month, if an account has no bill yet |

They are off until you turn them on in **Settings → Reminders**. To set a reading
day, open the menu beside an account and tap **Edit**. Mark a bill as paid or add
the missing one, and its reminder is cancelled.

Reminders come at about 9 in the morning, from the phone itself, so they work
without internet. Some phones hold back notifications from apps you rarely open.
If yours don't come, turn off battery limits for the app in your phone's settings.

Even with notifications off, Home shows which accounts are still missing a bill.

## Your bills stay yours

No sign-up, no ads, and no internet access: the app doesn't ask Android for it.
Everything you type stays on your phone. Scanned bills are read on the phone too.

That also means there is no copy anywhere else unless you make one. In
**Settings → Backup** you can save all your accounts, bills and photos to a
file, in a place you choose, and restore them from it on this phone or a new one. Restoring
replaces what is in the app. The file is not locked, so anyone who has it can
read your bills.

Your phone's own backup may include your bills too, but its online copy leaves
out the photos. Without either, uninstalling
the app or clearing its data deletes them.

## Good to know

- You scan or type in your bills yourself. The app doesn't fetch them.
- Scanning fills in only what it can read clearly. Always check it against the
  paper bill.
- It can't see payments you make in GCash or Maya, so mark each bill as paid.
- The cost per kWh is the whole bill divided by its kWh, not your official rate.

## Install

1. On your Android phone, [download the app](https://github.com/warclarin/siga-companion/releases/latest/download/siga-companion.apk)
   and open the file.
2. If Android says your browser can't install apps, tap **Settings**, turn on
   **Allow from this source**, and go back.
3. Tap **Install**. Play Protect may warn you, because the app isn't on the
   Play Store.

To update, download it again and install it over the version you have. Your
bills stay. There is no iPhone download yet.

## Build it yourself

Made with [Flutter](https://flutter.dev) 3.50.4, Riverpod and
`shared_preferences`.

```sh
flutter pub get
flutter run
flutter analyze && flutter test
```

| Folder | What is in it |
|---|---|
| `lib/features/` | The screens: accounts, bills, scanning, receipts, payment, usage, year, sharing, reminders, backup, settings |
| `lib/data/` | Bills and accounts, and how they are saved on the phone |
| `lib/core/` | Theme, logo, languages, date and peso formats, shared widgets |
| `lib/providers.dart` | App state, and totals such as what is owed |

Every text is written in both languages, side by side: `t('Add bill', 'Magdagdag ng bill')`.

The app and notification icons are drawn in code. After changing `lib/core/widgets/app_logo.dart`,
run `flutter test tool/generate_icons.dart` to remake them.

GitHub Actions builds and signs each release when a version tag is pushed. The
steps are at the top of [release-apk.yml](.github/workflows/release-apk.yml).

## License

The code is under the [MIT license](LICENSE): use it, change it and share it, as
long as you keep the copyright notice. The Manrope font has its own
[license](assets/fonts/OFL.txt).

---

SIGA Companion is an independent project. It is not made by or connected with
NONECO. Check your official bill for the correct amount and due date.
