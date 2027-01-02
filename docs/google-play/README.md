# Putting the app on Google Play

Checked against Google's help pages on January 2, 2027. Rules change, so follow
Play Console where it says something else.

## Before you start

- **A developer account**, which has a one-time fee and an identity check.
- **12 testers for 14 days.** A personal account made after November 13, 2023
  must run a closed test with at least 12 people who stay in it for 14 days in a
  row before the app can go public. Ask a few more, in case some leave.
  ([Google's page](https://support.google.com/googleplay/android-developer/answer/14151465))
- **Android version.** New apps must target Android 16 (API 36), which this app
  does. API 37 is announced for August 2027.
  ([Google's page](https://developer.android.com/google/play/requirements/target-sdk))

## Signing: do this right the first time

Everyone who installed the APK from GitHub has a version signed with the
release key. Android only updates an app that is signed with the same key.

When Play Console asks about app signing, **choose to use your own existing key**
and upload the release key, encrypted with the tool Google gives you there
(PEPK). If you let Google make a new key, people with the GitHub version can't
update from Play. They would have to uninstall first, which deletes their bills.
([Google's page](https://support.google.com/googleplay/android-developer/answer/9842756))

Keep your own copy of the key and its passwords. You can't get it back from Google.

## Steps

1. Run the **Release APK** workflow by hand, or push a version tag. Download
   `siga-companion-play-bundle` from the run. It has the `.aab` file Play needs.
2. In Play Console, create the app: name below, default language English, app,
   free.
3. Set up app signing as above.
4. Fill in **App content** with the answers below.
5. Fill in the store listing with the text and pictures below.
6. Make a closed test, upload the `.aab`, and invite your testers.
7. After 14 days, apply for production access.

## App content answers

| Question | Answer |
|---|---|
| Privacy policy | `https://github.com/warclarin/siga-companion/blob/main/PRIVACY.md` |
| Ads | No |
| App access | Everything works without signing in |
| Data safety | No data collected, no data shared |
| Financial features | The app keeps a record of bills and opens GCash or Maya. It doesn't move or hold money. Read the list and choose "none" only if you agree that nothing on it applies. |
| Government app | No |
| Target audience | 18 and over is the simplest |
| Content rating | Fill in the questionnaire. Nothing in the app is violent, sexual or shared between users. |

## Store listing

**App name** (30 characters at most)

> SIGA Companion: Electric Bills

**Short description** (80 at most)

> Track electric bills for every house. Works offline. Unofficial, not by NONECO.

**Full description**

> One bill for home. One for the rental. Maybe one for your parents' house. SIGA Companion shows what you owe on all of them, what is late, and whether you are using more electricity than last month.
>
> • See your total unpaid and what is due next
> • Get reminders before a bill is due
> • Copy your account number and open GCash or Maya to pay
> • Compare your kWh and costs by month and by year
> • Scan a paper bill instead of typing it in
> • Keep photos of your receipts
> • Give each account its own icon or photo
> • See what you owe in a home screen widget
> • Use it in English or Filipino
> • Share a bill as a picture, for example with a tenant
> • Save a backup file and restore it on a new phone
>
> Your bills stay yours: no sign-up, no ads, and no internet access.
>
> You scan or type in your bills yourself. The app does not fetch them and cannot see your payments in GCash or Maya.
>
> SIGA Companion is an independent app. It is not made by, connected with or endorsed by NONECO, GCash or Maya. Check your official bill for the correct amount and due date.

**Pictures**

- App icon: `icon-512.png`
- Feature graphic: `feature-1024x500.png`
- Phone screenshots: the files in `docs/screenshots`

Made by `flutter test tool/generate_icons.dart`.

## One risk to check

Google removes apps that look like they come from another organization. The
listing says "unofficial" in several places for that reason. Before you pay the
fee, check that NONECO has no service named SIGA, and don't use its logo.
