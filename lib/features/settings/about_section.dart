import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/surfaces.dart';

/// Keep the same as in pubspec.yaml; a test compares them.
const _version = '1.3.0';

/// Adds the font to the licenses page. Flutter lists only packages by itself.
void registerFontLicense() => LicenseRegistry.addLicense(
  () => Stream.fromFuture(
    rootBundle
        .loadString('assets/fonts/OFL.txt')
        .then((text) => LicenseEntryWithLineBreaks(const [appFont], text)),
  ),
);

/// What the app is, who it is not from, and where the bills are kept.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(t('About', 'Tungkol sa app')),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Column(
          children: [
            ListTile(
              leading: AppLogo(size: 40),
              minLeadingWidth: 40,
              title: Text('SIGA Companion'),
              subtitle: Text(t('Version $_version', 'Bersyon $_version')),
            ),
            ListTile(
              leading: Icon(Icons.info_outline),
              minLeadingWidth: 40,
              isThreeLine: true,
              title: Text(t('Not an official app', 'Hindi opisyal na app')),
              subtitle: Text(
                t(
                  'Not made by or connected with NONECO. Check your official '
                      'bill for the correct amount and due date.',
                  'Hindi gawa ng NONECO at walang kaugnayan dito. Tingnan ang opisyal mong bill para sa tamang halaga at due date.',
                ),
              ),
            ),
            ListTile(
              leading: Icon(Icons.lock_outline),
              minLeadingWidth: 40,
              isThreeLine: true,
              title: Text(
                t(
                  'Your data stays on this phone',
                  'Nananatili sa phone na ito ang data mo',
                ),
              ),
              subtitle: Text(
                t(
                  'The app never sends your bills anywhere. Your phone’s own '
                      'backup may include them. Without that or a backup you saved '
                      'yourself, uninstalling the app deletes them.',
                  'Hindi kailanman ipinapadala ng app ang mga bill mo. Maaaring kasama ang mga ito sa sariling backup ng phone mo. Kung wala iyon o ang backup na ikaw mismo ang nag-save, mabubura ang mga ito kapag in-uninstall ang app.',
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              minLeadingWidth: 40,
              title: Text(
                t('Open-source licenses', 'Mga lisensyang open-source'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'SIGA Companion',
                applicationVersion: t('Version $_version', 'Bersyon $_version'),
                applicationIcon: const Padding(
                  padding: EdgeInsets.all(Gap.sm),
                  child: AppLogo(size: 64),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
