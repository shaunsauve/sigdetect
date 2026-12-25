import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'announcement_html.dart';

/// Renders an announcement fragment inside the app's own themed shell.
///
/// ADR-001 § *HTML fragment contract*: the body is a fragment, and the shell
/// styles the guaranteed element set — h1, h2, p, ul, li, b, a and `.divider`.
/// This widget is that shell: the element set is styled here, and a fragment
/// may add scoped classes of its own on top.
///
/// See also:
///   lib/ui/announcement_html.dart - the fragment parser.
///   lib/ui/announcement_dialog.dart - the surfaces this widget is shown in.
class AnnouncementFragment extends StatelessWidget {
  final String html;

  const AnnouncementFragment({super.key, required this.html});

  @override
  Widget build(BuildContext context) {
    final fragment = HtmlParser.parse(html);
    final blocks = _FragmentRenderer(fragment).render();
    if (blocks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }
}

class _FragmentRenderer {
  final HtmlFragment fragment;

  _FragmentRenderer(this.fragment);

  static const TextStyle _baseStyle = TextStyle(
    color: Colors.white70,
    fontSize: 14,
    height: 1.45,
  );

  List<Widget> render() => _renderNodes(fragment.nodes, _baseStyle);

  /// Lays out a run of nodes: inline content accumulates into one rich text
  /// run, block content becomes its own widget.
  List<Widget> _renderNodes(List<HtmlNode> nodes, TextStyle inherited, {String? transform}) {
    final widgets = <Widget>[];
    final spans = <InlineSpan>[];

    void flush() {
      if (spans.isEmpty) return;
      final trimmed = _trimEdges(spans);
      if (trimmed.isNotEmpty) {
        widgets.add(Text.rich(
          TextSpan(children: trimmed),
          style: inherited,
          textAlign: _textAlignFor(nodes),
        ));
      }
      spans.clear();
    }

    for (final node in nodes) {
      if (node.isText) {
        final text = _applyTransform(_collapse(node.text), transform);
        if (text.isEmpty) continue;
        spans.add(TextSpan(text: text, style: inherited));
        continue;
      }
      if (node.tag == 'br') {
        spans.add(const TextSpan(text: '\n'));
        continue;
      }
      if (node.tag == 'img') {
        // ADR-001: an image may or may not load and MUST NOT be load-bearing.
        continue;
      }
      final style = _styleFor(node, inherited);
      if (_isBoxed(node)) {
        flush();
        widgets.add(_boxed(node, style));
        continue;
      }
      if (HtmlParser.isBlockTag(node.tag)) {
        flush();
        widgets.add(_block(node, style));
        continue;
      }
      spans.addAll(_inlineSpans(node.children, style, transform: _transformOf(node) ?? transform));
    }
    flush();
    return widgets;
  }

  Widget _block(HtmlNode node, TextStyle inherited) {
    final style = _styleFor(node, inherited);
    final props = fragment.styleFor(node);
    switch (node.tag) {
      case 'h1':
        return _spaced(_rich(node, style.copyWith(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)), top: 4);
      case 'h2':
        return _spaced(_rich(node, style.copyWith(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)), top: 16);
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        return _spaced(_rich(node, style.copyWith(fontSize: 15, fontWeight: FontWeight.bold)), top: 12);
      case 'ul':
      case 'ol':
        return _list(node, style);
      case 'div':
        if (node.classes.contains('divider')) {
          return const Divider(color: Colors.white12, height: 24);
        }
        final children = _renderNodes(node.children, style, transform: _transformOf(node));
        if (children.isEmpty) return const SizedBox.shrink();
        return _decorate(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: children),
          ),
          props,
          style,
        );
      case 'blockquote':
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.only(left: 12),
          decoration: const BoxDecoration(
            border: Border(left: BorderSide(color: Colors.white24, width: 3)),
          ),
          child: _rich(node, style),
        );
      case 'pre':
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(6)),
          child: Text(node.children.map((c) => c.text).join(), style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: Colors.white70)),
        );
      default:
        final paragraph = _rich(node, style);
        return _decorate(_spaced(paragraph, top: 6), props, style);
    }
  }

  /// A bulleted or numbered list. ADR-001 guarantees the shell styles `ul`
  /// and `li`, so the marker is the shell's, not the fragment's.
  Widget _list(HtmlNode node, TextStyle inherited) {
    final ordered = node.tag == 'ol';
    final items = node.children.where((c) => c.tag == 'li').toList();
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final marker = ordered ? '${i + 1}.' : '•';
      rows.add(Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 18,
              child: Text(marker, style: inherited.copyWith(color: Colors.white54)),
            ),
            Expanded(child: _rich(item, inherited, tight: true)),
          ],
        ),
      ));
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: rows),
    );
  }

  /// An element with a background, a border or padding: rendered as a box
  /// rather than as text, because Flutter's text spans carry no box.
  Widget _boxed(HtmlNode node, TextStyle inherited) {
    final style = _styleFor(node, inherited);
    final props = fragment.styleFor(node);
    final decoration = BoxDecoration(
      color: _colorFrom(props['background-color'] ?? props['background']),
      border: _borderFrom(props['border']),
      borderRadius: _radiusFrom(props['border-radius']),
    );
    final padding = _paddingFrom(props['padding'], style.fontSize ?? 14);
    final child = node.children.isEmpty
        ? Text('', style: style)
        : Text.rich(TextSpan(children: _inlineSpans(node.children, style)), style: style);
    final box = Container(
      padding: padding,
      decoration: decoration,
      child: child,
    );
    final opacity = _opacityFrom(props['opacity']);
    return opacity == null ? box : Opacity(opacity: opacity, child: box);
  }

  /// The rich text of an element's inline content.
  Widget _rich(HtmlNode node, TextStyle inherited, {bool tight = false}) {
    final spans = _inlineSpans(node.children, inherited, transform: _transformOf(node));
    if (spans.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: tight ? 0 : 2, bottom: tight ? 0 : 2),
      child: Text.rich(
        TextSpan(children: _trimEdges(spans)),
        style: inherited,
        textAlign: _textAlignFor([node]),
      ),
    );
  }

  /// Inline content of an element, as spans.
  List<InlineSpan> _inlineSpans(List<HtmlNode> nodes, TextStyle inherited, {String? transform}) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node.isText) {
        final text = _applyTransform(_collapse(node.text), transform);
        if (text.isEmpty) continue;
        spans.add(TextSpan(text: text, style: inherited));
        continue;
      }
      switch (node.tag) {
        case 'br':
          spans.add(const TextSpan(text: '\n'));
          continue;
        case 'img':
          continue;
        case 'a':
          spans.add(_link(node, inherited));
          continue;
        case 'b':
        case 'strong':
          spans.addAll(_inlineSpans(node.children, _styleFor(node, inherited).copyWith(fontWeight: FontWeight.bold, color: Colors.white), transform: _transformOf(node) ?? transform));
          continue;
        case 'i':
        case 'em':
          spans.addAll(_inlineSpans(node.children, _styleFor(node, inherited).copyWith(fontStyle: FontStyle.italic), transform: _transformOf(node) ?? transform));
          continue;
        case 'code':
          spans.addAll(_inlineSpans(node.children, _styleFor(node, inherited).copyWith(fontFamily: 'monospace', fontSize: 13), transform: _transformOf(node) ?? transform));
          continue;
        case 'small':
          spans.addAll(_inlineSpans(node.children, _styleFor(node, inherited).copyWith(fontSize: 12, color: Colors.white54), transform: _transformOf(node) ?? transform));
          continue;
      }
      final style = _styleFor(node, inherited);
      if (_isBoxed(node)) {
        spans.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: _boxed(node, style)));
        continue;
      }
      spans.addAll(_inlineSpans(node.children, style, transform: _transformOf(node) ?? transform));
    }
    return spans;
  }

  /// A link: the app hands external URLs to the system browser, as ADR-001
  /// allows.
  InlineSpan _link(HtmlNode node, TextStyle inherited) {
    final style = _styleFor(node, inherited).copyWith(
      color: Colors.blueAccent,
      decoration: TextDecoration.underline,
    );
    final text = node.children.where((c) => c.isText).map((c) => c.text).join();
    final href = node.attributes['href'];
    if (href == null || href.isEmpty || text.isEmpty) {
      return TextSpan(children: _inlineSpans(node.children, style, transform: _transformOf(node)));
    }
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: GestureDetector(
        onTap: () => _openExternally(href),
        child: Text(text, style: style),
      ),
    );
  }

  Future<void> _openExternally(String href) async {
    final uri = Uri.tryParse(href);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// The resolved text style of an element: the shell's style, then the
  /// fragment's class rules, then its inline `style` attribute.
  TextStyle _styleFor(HtmlNode node, TextStyle inherited) {
    final props = fragment.styleFor(node);
    var style = inherited;
    final color = _colorFrom(props['color']);
    if (color != null) style = style.copyWith(color: color);
    final size = _sizeFrom(props['font-size'], style.fontSize ?? 14);
    if (size != null) style = style.copyWith(fontSize: size);
    final weight = _weightFrom(props['font-weight']);
    if (weight != null) style = style.copyWith(fontWeight: weight);
    if (props['font-style'] == 'italic') style = style.copyWith(fontStyle: FontStyle.italic);
    final spacing = _sizeFrom(props['letter-spacing'], style.fontSize ?? 14);
    if (spacing != null) style = style.copyWith(letterSpacing: spacing);
    return style;
  }

  /// Whether an element paints a box of its own.
  bool _isBoxed(HtmlNode node) {
    final props = fragment.styleFor(node);
    return (props['background-color'] ?? props['background'] ?? '').isNotEmpty ||
        (props['border'] ?? '').isNotEmpty ||
        (props['padding'] ?? '').isNotEmpty;
  }

  Widget _spaced(Widget child, {double top = 0}) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 4),
        child: child,
      );

  /// The `text-transform` an element declares, if any.
  String? _transformOf(HtmlNode node) => fragment.styleFor(node)['text-transform'];

  /// Applies a CSS `text-transform` to text.
  static String _applyTransform(String text, String? transform) {
    switch (transform) {
      case 'uppercase':
        return text.toUpperCase();
      case 'lowercase':
        return text.toLowerCase();
      case 'capitalize':
        return text
            .split(' ')
            .map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
            .join(' ');
      default:
        return text;
    }
  }

  /// Applies an element's margin and opacity to a block.
  Widget _decorate(Widget child, Map<String, String> props, TextStyle style) {
    final margin = _paddingFrom(props['margin'], style.fontSize ?? 14);
    final opacity = _opacityFrom(props['opacity']);
    Widget result = child;
    if (margin != null) {
      result = Padding(padding: margin, child: result);
    }
    if (opacity != null) {
      result = Opacity(opacity: opacity, child: result);
    }
    return result;
  }

  TextAlign? _textAlignFor(List<HtmlNode> nodes) {
    for (final node in nodes) {
      final align = fragment.styleFor(node)['text-align'];
      if (align == null) continue;
      switch (align) {
        case 'center':
          return TextAlign.center;
        case 'right':
          return TextAlign.right;
        case 'justify':
          return TextAlign.justify;
        case 'left':
          return TextAlign.left;
      }
    }
    return null;
  }

  /// Collapses whitespace the way HTML does: a run of whitespace is one
  /// space, and a line break in the source is not a line break on screen.
  static String _collapse(String text) => text.replaceAll(RegExp(r'\s+'), ' ');

  /// Trims the whitespace at both ends of a run of spans, so that the
  /// indentation of the source does not become visible padding.
  static List<InlineSpan> _trimEdges(List<InlineSpan> spans) {
    if (spans.isEmpty) return spans;
    final result = List<InlineSpan>.of(spans);
    for (var i = 0; i < result.length; i++) {
      final span = result[i];
      if (span is! TextSpan || span.children != null) break;
      var text = span.text ?? '';
      if (i == 0) text = text.replaceFirst(RegExp(r'^\s+'), '');
      if (i == result.length - 1) text = text.replaceFirst(RegExp(r'\s+$'), '');
      result[i] = TextSpan(text: text, style: span.style, recognizer: span.recognizer);
    }
    return result;
  }

  static Color? _colorFrom(String? raw) {
    if (raw == null) return null;
    final value = raw.trim().toLowerCase();
    if (value.isEmpty || value == 'currentcolor' || value == 'inherit') return null;
    if (value == 'transparent') return Colors.transparent;
    if (value.startsWith('#')) {
      final hex = value.substring(1);
      final expanded = hex.length == 3 || hex.length == 4
          ? hex.split('').map((c) => '$c$c').join()
          : hex;
      if (expanded.length != 6 && expanded.length != 8) return null;
      final value32 = int.tryParse(expanded, radix: 16);
      if (value32 == null) return null;
      if (expanded.length == 8) {
        return Color(value32).withValues(alpha: ((value32 >> 24) & 0xFF).toDouble());
      }
      return Color(0xFF000000 | value32);
    }
    final rgb = RegExp(r'^rgba?\(([^)]+)\)$').firstMatch(value);
    if (rgb != null) {
      final parts = rgb.group(1)!.split(',').map((p) => p.trim()).toList();
      if (parts.length < 3) return null;
      final r = int.tryParse(parts[0]);
      final g = int.tryParse(parts[1]);
      final b = int.tryParse(parts[2]);
      if (r == null || g == null || b == null) return null;
      final alpha = parts.length > 3 ? double.tryParse(parts[3]) ?? 1 : 1;
      return Color.fromRGBO(r, g, b, alpha.clamp(0, 1).toDouble());
    }
    return _namedColors[value];
  }

  static const _namedColors = <String, Color>{
    'white': Colors.white,
    'black': Colors.black,
    'red': Colors.red,
    'green': Colors.green,
    'blue': Colors.blue,
    'yellow': Colors.yellow,
    'orange': Colors.orange,
    'purple': Colors.purple,
    'grey': Colors.grey,
    'gray': Colors.grey,
    'silver': Colors.grey,
  };

  static double? _sizeFrom(String? raw, double base) {
    if (raw == null) return null;
    final value = raw.trim().toLowerCase();
    if (value.isEmpty) return null;
    final match = RegExp(r'^(-?[\d.]+)(px|em|rem|%)?$').firstMatch(value);
    if (match == null) return null;
    final number = double.tryParse(match.group(1)!);
    if (number == null) return null;
    switch (match.group(2)) {
      case 'em':
      case 'rem':
        return number * base;
      case '%':
        return base * number / 100;
      default:
        return number;
    }
  }

  static FontWeight? _weightFrom(String? raw) {
    if (raw == null) return null;
    final value = raw.trim().toLowerCase();
    if (value == 'bold') return FontWeight.bold;
    if (value == 'normal' || value == 'lighter') return FontWeight.normal;
    final number = int.tryParse(value);
    if (number == null) return null;
    return FontWeight.values.firstWhere(
      (w) => w.value >= number,
      orElse: () => FontWeight.w900,
    );
  }

  static Border? _borderFrom(String? raw) {
    if (raw == null) return null;
    final value = raw.trim();
    if (value.isEmpty || value == 'none') return null;
    final colorMatch = RegExp(r'(#[0-9a-fA-F]{3,8}|rgba?\([^)]+\)|\b[a-z]+\b)').firstMatch(value);
    final color = _colorFrom(colorMatch?.group(0)) ?? Colors.white24;
    final widthMatch = RegExp(r'^([\d.]+)px').firstMatch(value);
    final width = widthMatch == null ? 1.0 : (double.tryParse(widthMatch.group(1)!) ?? 1.0);
    return Border.all(color: color, width: width);
  }

  static BorderRadius? _radiusFrom(String? raw) {
    final radius = _sizeFrom(raw, 0);
    if (radius == null || radius <= 0) return null;
    return BorderRadius.circular(radius);
  }

  static EdgeInsets? _paddingFrom(String? raw, double base) {
    if (raw == null) return null;
    final parts = raw.trim().toLowerCase().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final sizes = parts.map((p) => _sizeFrom(p, base) ?? 0).toList();
    switch (sizes.length) {
      case 1:
        return EdgeInsets.all(sizes[0]);
      case 2:
        return EdgeInsets.symmetric(vertical: sizes[0], horizontal: sizes[1]);
      case 3:
        return EdgeInsets.only(top: sizes[0], left: sizes[1], right: sizes[1], bottom: sizes[2]);
      default:
        return EdgeInsets.fromLTRB(sizes[3], sizes[0], sizes[1], sizes[2]);
    }
  }

  static double? _opacityFrom(String? raw) {
    if (raw == null) return null;
    final value = double.tryParse(raw.trim());
    if (value == null) return null;
    return value.clamp(0.0, 1.0);
  }
}
