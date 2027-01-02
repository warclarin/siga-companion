import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/widget_pages.dart';

/// Overridden in tests, which have no home screen.
final homeWidgetProvider = Provider<HomeWidget>((ref) => const PhoneWidget());

abstract interface class HomeWidget {
  /// Makes [pages] the only ones the widget shows.
  Future<void> show(List<WidgetPage> pages);
}

/// Hands the pages to the phone, which keeps them for when the app is closed.
/// The other half is in BillsWidget.kt.
class PhoneWidget implements HomeWidget {
  const PhoneWidget();

  static const _channel = MethodChannel('com.warren.sigacompanion/widget');

  @override
  Future<void> show(List<WidgetPage> pages) =>
      _channel.invokeMethod<void>('show', encodeWidgetPages(pages));
}

/// The form BillsWidget.kt reads.
String encodeWidgetPages(List<WidgetPage> pages) => jsonEncode([
  for (final page in pages)
    {
      // Days as "2026-12-25", which sort as text. Empty comes before them all.
      'from': page.from?.toIso8601String().substring(0, 10) ?? '',
      'label': page.label,
      'headline': page.headline,
      'overdue': page.overdue,
      'detail': page.detail,
    },
]);
