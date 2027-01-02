import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/surfaces.dart';

/// Keep the same as in pubspec.yaml; a test compares them.
const _version = '1.2.0';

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
      const SectionHeader('About'),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Column(
          children: [
            const ListTile(
              leading: AppLogo(size: 40),
              minLeadingWidth: 40,
              title: Text('SIGA Companion'),
              subtitle: Text('Version $_version'),
            ),
            const ListTile(
              leading: Icon(Icons.info_outline),
              minLeadingWidth: 40,
              isThreeLine: true,
              title: Text('Not an official app'),
              subtitle: Text(
                'Not made by or connected with NONECO. Check your official '
                'bill for the correct amount and due date.',
              ),
            ),
            const ListTile(
              leading: Icon(Icons.lock_outline),
              minLeadingWidth: 40,
              isThreeLine: true,
              title: Text('Your data stays on this phone'),
              subtitle: Text(
                'The app never sends your bills anywhere. Your phone’s own '
                'backup may include them. Without that or a backup you saved '
                'yourself, uninstalling the app deletes them.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              minLeadingWidth: 40,
              title: const Text('Open-source licenses'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'SIGA Companion',
                applicationVersion: 'Version $_version',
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
