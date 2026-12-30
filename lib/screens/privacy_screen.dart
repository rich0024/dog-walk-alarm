import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The privacy policy, kept in the app so it opens without a connection.
/// Keep it the same as the public page linked from the stores, and update
/// both before the app starts to collect anything (ads, accounts).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = [
    (
      'What stays on your phone',
      'The app saves your alarms, your dog\'s name and outfit, your stars and '
          'your best times. This information is stored only on your phone and '
          'is never sent to us. If you back up your phone, your phone\'s own '
          'backup service may include it.',
    ),
    (
      'Permissions',
      'The app asks for permission to set alarms and, on Android, to show '
          'notifications. It uses them only to ring your alarms. The app does '
          'not use your location, camera, microphone, contacts or photos.',
    ),
    (
      'Third parties',
      'The app has no ads, no analytics, no accounts and no tracking. It does '
          'not share data with anyone.',
    ),
    (
      'Deleting your data',
      'Delete the app to remove everything it saved. Since we hold no data '
          'about you, there is nothing for us to delete.',
    ),
    (
      'Test versions and store reports',
      'If you use a test version, or choose to share app analytics with '
          'developers, Apple or Google may send us crash reports and feedback '
          'under their own privacy policies. We use them only to fix the app.',
    ),
    (
      'Questions',
      'Our contact details are on the app\'s support page, linked from its '
          'store page.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.navy,
      appBar: AppBar(
        backgroundColor: Palette.navy,
        foregroundColor: Palette.cream,
        title: Text('Privacy policy', style: nunito(26, 800)),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          children: [
            Text(
              'Dog Walk Alarm does not collect, share or sell any personal '
              'data.',
              style: nunito(18, 700),
            ),
            for (final (title, body) in _sections) ...[
              const SizedBox(height: 20),
              Text(title, style: nunito(18, 800, color: Palette.orange)),
              const SizedBox(height: 4),
              Text(body, style: nunito(16, 600)),
            ],
          ],
        ),
      ),
    );
  }
}
