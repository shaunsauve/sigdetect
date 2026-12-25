import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sigdetect/ui/announcement_fragment.dart';
import 'package:sigdetect/ui/announcement_html.dart';

/// The announcement fragment parser (ADR-001 § *HTML fragment contract*).
///
/// The fragment is authored by hand and served verbatim, so the parser's job
/// is to keep the element set the shell guarantees and to refuse the one rule
/// that could repaint the host's page.
void main() {
  test('keeps the element set the shell styles', () {
    final fragment = HtmlParser.parse('''
      <h2>What it does</h2>
      <p>Matches on <b>part</b> of a name &mdash; type <b>Office</b>.</p>
      <ul>
        <li>Scans <b>BLE</b> and <b>Wi-Fi</b>.</li>
      </ul>
      <div class="divider"></div>
      <p><a href="https://example.test/help">Help</a></p>
    ''');

    final headings = fragment.nodes.where((n) => n.tag == 'h2');
    expect(headings, hasLength(1));

    final paragraph = fragment.nodes.firstWhere((n) => n.tag == 'p');
    expect(paragraph.children.where((c) => c.tag == 'b'), hasLength(2));
    // The entity is decoded, not passed through to the screen.
    expect(paragraph.children.where((c) => c.isText).map((c) => c.text).join(), contains('—'));

    final list = fragment.nodes.firstWhere((n) => n.tag == 'ul');
    expect(list.children.where((c) => c.tag == 'li'), hasLength(1));

    final divider = fragment.nodes.firstWhere((n) => n.classes.contains('divider'));
    expect(divider.tag, 'div');

    final link = fragment.nodes.where((n) => n.tag == 'p').last.children.firstWhere((c) => c.tag == 'a');
    expect(link.attributes['href'], 'https://example.test/help');
  });

  test('honours the fragment\'s own scoped classes and refuses shell-wide rules', () {
    final fragment = HtmlParser.parse('''
      <style>
        .ann-badge { color: #8fdcff; font-size: 11px; }
        body { background: #000; }
        h2 { color: red; }
      </style>
      <span class="ann-badge">Version 1.0.0</span>
    ''');

    expect(fragment.classRules['ann-badge'], {'color': '#8fdcff', 'font-size': '11px'});
    // A rule that targets the shell's own page is dropped, not applied.
    expect(fragment.classRules.containsKey('body'), isFalse);
    // Element selectors are the shell's business, not the fragment's.
    expect(fragment.classRules.containsKey('h2'), isFalse);

    final badge = fragment.nodes.firstWhere((n) => n.classes.contains('ann-badge'));
    expect(fragment.styleFor(badge)['color'], '#8fdcff');
  });

  testWidgets('the published announcement renders in the shell', (WidgetTester tester) async {
    // WHY this file: the fragment the server actually serves is the one that
    // has to render — a parser that handles the sample but not the real
    // announcement is a parser that breaks on release day.
    final html = File('website/functions/latest_announcement/announcements/2026-12-23.html').readAsStringSync();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: AnnouncementFragment(html: html))),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Version 1.0.0'), findsWidgets);
    expect(find.textContaining('What it does'), findsWidgets);
    expect(find.textContaining('Bluetooth Low Energy'), findsWidgets);
    expect(find.byType(Divider), findsOneWidget);
  });
}
