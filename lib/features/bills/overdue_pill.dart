import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/widgets/surfaces.dart';

/// Says how many bills are overdue. Give [of] when the amount beside it also
/// covers bills that are not.
class OverduePill extends StatelessWidget {
  const OverduePill(this.count, {super.key, this.of});

  final int count;
  final int? of;

  @override
  Widget build(BuildContext context) {
    final all = of ?? count;
    return StatusPill(
      label: t(
        '${all == count ? '$count' : '$count of $all'} '
            '${all == 1 ? 'bill' : 'bills'} overdue',
        '${all == count ? '$count' : '$count sa $all'} bill ang overdue',
      ),
      icon: Icons.error_outline,
      tone: Tone.danger,
    );
  }
}
