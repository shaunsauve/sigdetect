import 'package:flutter/material.dart';

import '../models/announcement.dart';
import 'announcement_fragment.dart';

/// Shows one announcement in the app's own dark shell.
///
/// See also:
///   lib/ui/announcement_fragment.dart - the shell that renders the fragment.
///   lib/state/announcement_controller.dart - owns what is shown and when.
Future<void> showAnnouncementDialog(BuildContext context, Announcement announcement) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      title: const Text('Announcement', style: TextStyle(color: Colors.white, fontSize: 18)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 520),
        child: SingleChildScrollView(
          child: AnnouncementFragment(html: announcement.html),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// The first-run consent prompt for the analytics piggyback.
///
/// WHY the wording names what is *not* sent: the request that fetches an
/// announcement also carries the analytics event, and the promise that the
/// user's searches and surroundings stay on the device is the promise that
/// makes the request acceptable at all.
Future<bool?> showAnalyticsConsentDialog(
  BuildContext context, {
  required bool initialValue,
}) {
  var agreed = initialValue;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Help improve sigdetect', style: TextStyle(color: Colors.white, fontSize: 18)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'sigdetect can send anonymous statistics to the developer: the app '
                  'version, the platform, how many times you have launched the app, '
                  'your language, and rough counts of what you have saved on this device.',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Your search terms, the devices you scan, your location and anything '
                  'that identifies you or your phone are never sent — they stay on this '
                  'device.',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 12),
                const Text(
                  'This is off by default. If you leave it off, only the app version '
                  'and a random install ID are sent, so the developer can count '
                  'installs.',
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: agreed,
                  onChanged: (value) => setState(() => agreed = value ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: Colors.blueAccent,
                  checkColor: Colors.black,
                  title: const Text(
                    'Send anonymous usage statistics',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, agreed),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
