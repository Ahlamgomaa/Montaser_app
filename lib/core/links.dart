import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether this is the App Store build.
///
/// Used only where the App Store asks for something the Android app does
/// differently.
bool get onIphone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// The shop's own pages, and the way out of the app to reach them.
abstract final class Links {
  static final privacy = Uri.parse('https://montasereg.com/policies/privacy');
  static final terms = Uri.parse('https://montasereg.com/policies/terms');

  /// Open a page of the shop's website.
  static Future<void> open(BuildContext context, Uri page) =>
      _launch(context, page, 'تعذّر فتح الصفحة. تجدها على $page');

  /// Ring the shop. Says the number where the device cannot make calls.
  static Future<void> call(BuildContext context, String phone) => _launch(
    context,
    Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), '')),
    'اتصل بنا على $phone',
  );

  static Future<void> _launch(
    BuildContext context,
    Uri target,
    String otherwise,
  ) async {
    final messenger = ScaffoldMessenger.of(context);

    var opened = false;

    try {
      opened = await launchUrl(target, mode: LaunchMode.externalApplication);
    } on Exception {
      /* Nothing on this device answers to it. Said below. */
    }

    if (!opened) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(otherwise)));
    }
  }
}

/// The two policy pages side by side, for screens that only need to offer them.
class PolicyLinks extends StatelessWidget {
  const PolicyLinks({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      TextButton(
        onPressed: () => Links.open(context, Links.privacy),
        child: const Text('سياسة الخصوصية'),
      ),
      TextButton(
        onPressed: () => Links.open(context, Links.terms),
        child: const Text('الشروط والأحكام'),
      ),
    ],
  );
}
