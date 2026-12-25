/// A tolerant parser for announcement HTML fragments (ADR-001 § *HTML fragment
/// contract*).
///
/// WHY a parser and not a WebView: ADR-001 fixes the element set a shell must
/// style — h1, h2, p, ul, li, b, a, `.divider` — and a fragment may add scoped
/// classes of its own. That set is small enough to render natively, which
/// keeps the app free of a WebView dependency and of the JavaScript surface
/// one would bring with it.
///
/// The parser is deliberately forgiving: an announcement is authored by hand
/// and served verbatim, so an unclosed tag or a stray `<` must degrade, never
/// throw.
///
/// See also:
///   lib/ui/announcement_fragment.dart - renders the tree this produces.
library;

/// One node of a parsed fragment.
class HtmlNode {
  /// The tag name, lower-cased. Empty for a text node.
  final String tag;

  /// The text of a text node. Empty for an element node.
  final String text;

  final Map<String, String> attributes;
  final List<HtmlNode> children;

  HtmlNode({
    required this.tag,
    this.text = '',
    Map<String, String>? attributes,
    List<HtmlNode>? children,
  })  : attributes = attributes ?? const {},
        children = children ?? [];

  bool get isText => tag.isEmpty;

  /// The element's classes.
  List<String> get classes =>
      (attributes['class'] ?? '').split(RegExp(r'\s+')).where((c) => c.isNotEmpty).toList();

  /// The element's inline `style` declarations, lower-cased property names.
  Map<String, String> get inlineStyles => HtmlParser.parseDeclarations(attributes['style'] ?? '');

  @override
  String toString() => isText ? 'text("$text")' : '<$tag $attributes>';
}

/// A parsed fragment: the element tree plus the CSS the fragment declared.
class HtmlFragment {
  final List<HtmlNode> nodes;

  /// Class name → declaration map, from the fragment's own `<style>` blocks.
  final Map<String, Map<String, String>> classRules;

  const HtmlFragment({required this.nodes, required this.classRules});

  /// The declarations that apply to [node]: the rules of its classes, with
  /// its inline `style` attribute taking precedence.
  Map<String, String> styleFor(HtmlNode node) {
    final merged = <String, String>{};
    for (final className in node.classes) {
      merged.addAll(classRules[className] ?? const {});
    }
    merged.addAll(node.inlineStyles);
    return merged;
  }
}

/// Parses HTML fragments into [HtmlFragment]s.
class HtmlParser {
  static const _voidTags = {'br', 'hr', 'img', 'meta', 'link', 'input', 'source', 'wbr'};

  /// Elements that open a block. Everything else is inline.
  static const _blockTags = {
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
    'p', 'ul', 'ol', 'li', 'div', 'blockquote', 'pre',
    'section', 'article', 'header', 'footer', 'main', 'aside', 'figure', 'table', 'tr',
  };

  /// Parses [source] into a fragment.
  static HtmlFragment parse(String source) {
    final nodes = <HtmlNode>[];
    final stack = <HtmlNode>[];
    final classRules = <String, Map<String, String>>{};

    void append(HtmlNode node) {
      if (stack.isEmpty) {
        nodes.add(node);
      } else {
        stack.last.children.add(node);
      }
    }

    void addText(String raw) {
      if (raw.isEmpty) return;
      append(HtmlNode(tag: '', text: decodeEntities(raw)));
    }

    var i = 0;
    while (i < source.length) {
      final lt = source.indexOf('<', i);
      if (lt < 0) {
        addText(source.substring(i));
        break;
      }
      if (lt > i) addText(source.substring(i, lt));

      if (source.startsWith('<!--', lt)) {
        final end = source.indexOf('-->', lt + 4);
        i = end < 0 ? source.length : end + 3;
        continue;
      }
      if (source.startsWith('<!', lt)) {
        final end = source.indexOf('>', lt);
        i = end < 0 ? source.length : end + 1;
        continue;
      }

      final tagEnd = _findTagEnd(source, lt);
      if (tagEnd < 0) {
        addText(source.substring(lt));
        break;
      }
      final raw = source.substring(lt + 1, tagEnd).trim();
      i = tagEnd + 1;

      if (raw.startsWith('/')) {
        final name = raw.substring(1).trim().toLowerCase();
        for (var s = stack.length - 1; s >= 0; s--) {
          if (stack[s].tag == name) {
            stack.removeRange(s, stack.length);
            break;
          }
        }
        continue;
      }

      final selfClosing = raw.endsWith('/');
      final body = selfClosing ? raw.substring(0, raw.length - 1) : raw;
      final name = _tagName(body);

      if (name == 'style') {
        final close = _indexOfIgnoreCase(source, '</style', i);
        final css = close < 0 ? source.substring(i) : source.substring(i, close);
        _collectCss(css, classRules);
        i = close < 0 ? source.length : _findTagEnd(source, close) + 1;
        continue;
      }
      if (name == 'script') {
        final close = _indexOfIgnoreCase(source, '</script', i);
        i = close < 0 ? source.length : _findTagEnd(source, close) + 1;
        continue;
      }

      final node = HtmlNode(tag: name, attributes: _attributes(body));
      append(node);
      if (!selfClosing && !_voidTags.contains(name)) stack.add(node);
    }

    return HtmlFragment(nodes: nodes, classRules: classRules);
  }

  /// Whether [tag] opens a block (a paragraph, a heading, a list).
  static bool isBlockTag(String tag) => _blockTags.contains(tag);

  /// Parses `a: b; c: d` into a map with lower-cased property names.
  static Map<String, String> parseDeclarations(String css) {
    final declarations = <String, String>{};
    for (final declaration in css.split(';')) {
      final colon = declaration.indexOf(':');
      if (colon < 0) continue;
      final property = declaration.substring(0, colon).trim().toLowerCase();
      final value = declaration.substring(colon + 1).trim();
      if (property.isEmpty || value.isEmpty) continue;
      declarations[property] = value;
    }
    return declarations;
  }

  /// Decodes the HTML entities an announcement is likely to use.
  static String decodeEntities(String input) {
    if (!input.contains('&')) return input;
    return input.replaceAllMapped(_entityPattern, (match) {
      final entity = match.group(1)!;
      if (entity.startsWith('#')) {
        final isHex = entity.length > 1 && (entity[1] == 'x' || entity[1] == 'X');
        final digits = isHex ? entity.substring(2) : entity.substring(1);
        final code = int.tryParse(digits, radix: isHex ? 16 : 10);
        if (code == null) return match.group(0)!;
        return String.fromCharCode(code);
      }
      return _entities[entity] ?? match.group(0)!;
    });
  }

  static final RegExp _entityPattern = RegExp(r'&(#x?[0-9A-Fa-f]+|[a-zA-Z]+);');

  static const _entities = <String, String>{
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': ' ',
    'mdash': '—',
    'ndash': '–',
    'hellip': '…',
    'lsquo': '‘',
    'rsquo': '’',
    'ldquo': '“',
    'rdquo': '”',
    'copy': '©',
    'reg': '®',
    'middot': '·',
    'bull': '•',
    'times': '×',
  };

  static String _tagName(String body) {
    final match = RegExp(r'^[a-zA-Z][a-zA-Z0-9]*').firstMatch(body);
    return match == null ? '' : match.group(0)!.toLowerCase();
  }

  static Map<String, String> _attributes(String body) {
    final attributes = <String, String>{};
    final pattern = RegExp(
      r'''([a-zA-Z_:][-a-zA-Z0-9_:.]*)\s*(?:=\s*("([^"]*)"|'([^']*)'|([^\s"'>]+)))?''',
    );
    for (final match in pattern.allMatches(body)) {
      final name = match.group(1)!.toLowerCase();
      final value = match.group(3) ?? match.group(4) ?? match.group(5) ?? '';
      attributes[name] = decodeEntities(value);
    }
    return attributes;
  }

  /// Finds the `>` that closes a tag, ignoring any inside a quoted value.
  static int _findTagEnd(String source, int start) {
    var quote = '';
    for (var i = start + 1; i < source.length; i++) {
      final char = source[i];
      if (quote.isNotEmpty) {
        if (char == quote) quote = '';
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        continue;
      }
      if (char == '>') return i;
    }
    return -1;
  }

  static int _indexOfIgnoreCase(String source, String needle, int from) =>
      source.toLowerCase().indexOf(needle.toLowerCase(), from);

  /// Collects the class rules a fragment declared in its `<style>` blocks.
  ///
  /// WHY only class selectors are honoured: ADR-001 lets a fragment style
  /// itself through scoped classes, and the shell owns every element rule.
  /// A rule targeting `html` or `body` is dropped outright — that is the one
  /// way a fragment can repaint the host's page.
  static void _collectCss(String css, Map<String, Map<String, String>> out) {
    final rulePattern = RegExp(r'([^{}]+)\{([^{}]*)\}');
    for (final match in rulePattern.allMatches(css)) {
      final selector = match.group(1)!.trim();
      if (selector.toLowerCase().contains('html') || selector.toLowerCase().contains('body')) {
        continue;
      }
      for (final part in selector.split(',')) {
        final name = part.trim();
        if (!name.startsWith('.') || name.length < 2) continue;
        final className = name.substring(1).trim();
        if (className.isEmpty) continue;
        final declarations = out.putIfAbsent(className, () => <String, String>{});
        declarations.addAll(parseDeclarations(match.group(2)!));
      }
    }
  }
}
