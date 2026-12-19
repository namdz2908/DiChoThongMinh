import 'dart:convert';

/// A plain-text projection, never an HTML renderer or browser context.
/// Attributes/URLs are ignored; active/non-text blocks are omitted.
String recipeInstructionsText(String html) {
  final output = StringBuffer();
  const blocked = {
    'script',
    'style',
    'noscript',
    'iframe',
    'object',
    'head',
    'svg',
    'math',
    'template',
  };
  const breaks = {
    'p',
    'div',
    'br',
    'li',
    'ul',
    'ol',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'tr',
    'pre',
    'section',
    'article',
    'blockquote',
  };
  var index = 0;
  while (index < html.length) {
    if (html.startsWith('<!--', index)) {
      final end = html.indexOf('-->', index + 4);
      index = end < 0 ? html.length : end + 3;
      continue;
    }
    if (html[index] != '<' ||
        index + 1 == html.length ||
        !RegExp(r'[A-Za-z/!?]').hasMatch(html[index + 1])) {
      output.write(html[index++]);
      continue;
    }
    var end = index + 1;
    String? quote;
    for (; end < html.length; end++) {
      final char = html[end];
      if (quote != null) {
        if (char == quote) quote = null;
      } else if (char == '"' || char == "'") {
        quote = char;
      } else if (char == '>') {
        break;
      }
    }
    if (end == html.length) {
      output.write(html.substring(index));
      break;
    }
    final content = html.substring(index + 1, end).trim();
    final match = RegExp(r'^/?\s*([A-Za-z][A-Za-z0-9:-]*)').firstMatch(content);
    final tag = match?.group(1)?.toLowerCase();
    if (tag != null &&
        blocked.contains(tag) &&
        !content.startsWith('/') &&
        !content.endsWith('/')) {
      final closing = RegExp(
        '</$tag\\s*>',
        caseSensitive: false,
      ).firstMatch(html.substring(end + 1));
      index = closing == null ? html.length : end + 1 + closing.end;
      continue;
    }
    if (breaks.contains(tag)) output.write('\n');
    if (tag == 'li' && !content.startsWith('/')) output.write('• ');
    index = end + 1;
  }
  final decoded = output.toString().replaceAllMapped(
    RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[A-Za-z][A-Za-z0-9]*);'),
    (match) {
      final entity = match[1]!;
      const named = {
        'amp': '&',
        'lt': '<',
        'gt': '>',
        'quot': '"',
        'apos': "'",
        'nbsp': ' ',
        'ndash': '–',
        'mdash': '—',
        'hellip': '…',
        'bull': '•',
        'deg': '°',
        'frac12': '½',
      };
      if (named.containsKey(entity)) return named[entity]!;
      final code = entity.startsWith('#x')
          ? int.tryParse(entity.substring(2), radix: 16)
          : entity.startsWith('#')
          ? int.tryParse(entity.substring(1))
          : null;
      if (code != null &&
          code > 0 &&
          code <= 0x10FFFF &&
          (code < 0xD800 || code > 0xDFFF)) {
        return String.fromCharCodes([code]);
      }
      return match[0]!;
    },
  );
  return decoded
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'[ \t\r\f]+'), ' ').trim())
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

String? recipeInstructionsHtml(String text) {
  final value = text.trim();
  if (value.isEmpty) return null;
  return '<p>${const HtmlEscape(HtmlEscapeMode.element).convert(value).replaceAll('\n', '<br>')}</p>';
}
