/// Parse Markdown into markflow document nodes.
import 'package:markdown/markdown.dart' as md;

import '../markflow_block.dart';
import '../markflow_document.dart';
import '../markflow_id.dart';
import '../markflow_inline.dart';
import 'markdown_config.dart';

/// Parse a Markdown string into a [MarkflowDocument].
MarkflowDocument parseMarkdownToDocument(
  String markdown, {
  MarkflowBlockIdGenerator? idGenerator,
  MarkflowMarkdownConfig config = const MarkflowMarkdownConfig(),
}) {
  final generator = idGenerator ?? MarkflowBlockIdGenerator();
  if (config.incrementalParsing) {
    final chunks = _splitMarkdownIntoChunks(markdown);
    return parseMarkdownBlocksToDocument(
      chunks,
      idGenerator: generator,
      config: config,
    );
  }
  final document = md.Document(
    encodeHtml: false,
    extensionSet: config.resolvedExtensionSet,
  );
  final nodes = document.parse(markdown);
  final blocks = _parseBlockNodes(nodes, generator);
  if (blocks.isEmpty) {
    return MarkflowDocument.empty(idGenerator: generator);
  }
  return MarkflowDocument.fromBlocks(blocks, idGenerator: generator);
}

/// Parse a list of Markdown chunks into a [MarkflowDocument].
MarkflowDocument parseMarkdownBlocksToDocument(
  List<String> blocks, {
  MarkflowBlockIdGenerator? idGenerator,
  MarkflowMarkdownConfig config = const MarkflowMarkdownConfig(),
}) {
  final generator = idGenerator ?? MarkflowBlockIdGenerator();
  final document = md.Document(
    encodeHtml: false,
    extensionSet: config.resolvedExtensionSet,
  );
  final parsedBlocks = <MarkflowBlock>[];
  for (final block in blocks) {
    if (block.trim().isEmpty) {
      continue;
    }
    final nodes = document.parse(block);
    parsedBlocks.addAll(_parseBlockNodes(nodes, generator));
  }
  if (parsedBlocks.isEmpty) {
    return MarkflowDocument.empty(idGenerator: generator);
  }
  return MarkflowDocument.fromBlocks(parsedBlocks, idGenerator: generator);
}

/// Parse Markdown inline content into inline nodes.
List<MarkflowInlineNode> parseInlineMarkdown(
  String markdown, {
  MarkflowMarkdownConfig config = const MarkflowMarkdownConfig(),
}) {
  final document = md.Document(
    encodeHtml: false,
    extensionSet: config.resolvedExtensionSet,
  );
  final nodes = document.parseInline(markdown);
  return _parseInlineNodes(nodes);
}

List<MarkflowBlock> _parseBlockNodes(
  List<md.Node> nodes,
  MarkflowBlockIdGenerator idGenerator,
) {
  final blocks = <MarkflowBlock>[];
  final pendingInline = <MarkflowInlineNode>[];

  void flushInline() {
    if (pendingInline.isEmpty) {
      return;
    }
    blocks.add(
      MarkflowParagraphBlock(
        id: idGenerator.nextId(),
        inline: List.of(pendingInline),
      ),
    );
    pendingInline.clear();
  }

  for (final node in nodes) {
    if (node is md.Text) {
      if (node.text.isNotEmpty) {
        pendingInline.add(MarkflowInlineText(node.text));
      }
      continue;
    }
    if (node is md.Element) {
      final tag = node.tag;
      if (_isBlockTag(tag)) {
        flushInline();
        final block = _parseBlockElement(node, idGenerator);
        if (block != null) {
          blocks.add(block);
        }
      } else {
        pendingInline.addAll(_parseInlineNodes([node]));
      }
    }
  }

  flushInline();
  return blocks;
}

bool _isBlockTag(String tag) {
  return tag == 'p' ||
      tag == 'blockquote' ||
      tag == 'ul' ||
      tag == 'ol' ||
      tag == 'pre' ||
      tag == 'hr' ||
      _isHeadingTag(tag);
}

MarkflowBlock? _parseBlockElement(
  md.Element element,
  MarkflowBlockIdGenerator idGenerator,
) {
  switch (element.tag) {
    case 'p':
      return MarkflowParagraphBlock(
        id: idGenerator.nextId(),
        inline: _parseInlineNodes(element.children ?? const []),
      );
    case 'blockquote':
      final children = _parseBlockNodes(
        element.children ?? const [],
        idGenerator,
      );
      final callout = _parseCallout(children, idGenerator);
      if (callout != null) {
        return callout;
      }
      return MarkflowBlockQuoteBlock(
        id: idGenerator.nextId(),
        children: children,
      );
    case 'ul':
    case 'ol':
      return _parseList(element, idGenerator);
    case 'pre':
      return _parseCodeBlock(element, idGenerator);
    case 'hr':
      return MarkflowThematicBreakBlock(id: idGenerator.nextId());
    default:
      if (_isHeadingTag(element.tag)) {
        final level = int.tryParse(element.tag.substring(1)) ?? 1;
        return MarkflowHeadingBlock(
          id: idGenerator.nextId(),
          level: level.clamp(1, 6),
          inline: _parseInlineNodes(element.children ?? const []),
        );
      }
  }

  final fallbackText = element.textContent;
  if (fallbackText.isEmpty) {
    return null;
  }
  return MarkflowParagraphBlock(
    id: idGenerator.nextId(),
    inline: [MarkflowInlineText(fallbackText)],
  );
}

MarkflowBlock _parseCodeBlock(
  md.Element element,
  MarkflowBlockIdGenerator idGenerator,
) {
  md.Element? codeElement;
  final children = element.children;
  if (children != null && children.isNotEmpty && children.first is md.Element) {
    final first = children.first as md.Element;
    if (first.tag == 'code') {
      codeElement = first;
    }
  }

  final rawCode = codeElement?.textContent ?? element.textContent;
  final code = _trimTrailingNewline(rawCode);
  String? info;
  final className = codeElement?.attributes['class'];
  if (className != null && className.startsWith('language-')) {
    info = className.substring('language-'.length);
  }

  return MarkflowCodeBlock(
    id: idGenerator.nextId(),
    code: code,
    info: info,
    fenced: true,
  );
}

MarkflowBlock _parseList(
  md.Element element,
  MarkflowBlockIdGenerator idGenerator,
) {
  final ordered = element.tag == 'ol';
  final start = int.tryParse(element.attributes['start'] ?? '');
  final itemElements = (element.children ?? const [])
      .whereType<md.Element>()
      .where((child) => child.tag == 'li')
      .toList();

  var tight = true;
  for (final item in itemElements) {
    final children = item.children ?? const [];
    if (children.any((node) => node is md.Element && node.tag == 'p')) {
      tight = false;
      break;
    }
  }

  final items = <MarkflowListItemBlock>[];
  for (final item in itemElements) {
    final children = _parseListItemChildren(
      item.children ?? const [],
      idGenerator,
    );
    items.add(
      MarkflowListItemBlock(
        id: idGenerator.nextId(),
        children: children,
      ),
    );
  }

  return MarkflowListBlock(
    id: idGenerator.nextId(),
    ordered: ordered,
    start: start,
    tight: tight,
    items: items,
  );
}

List<MarkflowBlock> _parseListItemChildren(
  List<md.Node> nodes,
  MarkflowBlockIdGenerator idGenerator,
) {
  final blocks = <MarkflowBlock>[];
  final pendingInline = <MarkflowInlineNode>[];

  void flushInline() {
    if (pendingInline.isEmpty) {
      return;
    }
    blocks.add(
      MarkflowParagraphBlock(
        id: idGenerator.nextId(),
        inline: List.of(pendingInline),
      ),
    );
    pendingInline.clear();
  }

  for (final node in nodes) {
    if (node is md.Text) {
      if (node.text.isNotEmpty) {
        pendingInline.add(MarkflowInlineText(node.text));
      }
      continue;
    }
    if (node is md.Element) {
      if (_isBlockTag(node.tag)) {
        flushInline();
        final block = _parseBlockElement(node, idGenerator);
        if (block != null) {
          blocks.add(block);
        }
      } else {
        pendingInline.addAll(_parseInlineNodes([node]));
      }
    }
  }

  flushInline();
  if (blocks.isEmpty) {
    blocks.add(
      MarkflowParagraphBlock(
        id: idGenerator.nextId(),
        inline: const [MarkflowInlineText('')],
      ),
    );
  }
  return blocks;
}

List<MarkflowInlineNode> _parseInlineNodes(List<md.Node> nodes) {
  final inline = <MarkflowInlineNode>[];

  for (final node in nodes) {
    if (node is md.Text) {
      if (node.text.isNotEmpty) {
        inline.add(MarkflowInlineText(node.text));
      }
      continue;
    }
    if (node is md.Element) {
      inline.addAll(_parseInlineElement(node));
    }
  }

  return inline;
}

List<MarkflowInlineNode> _parseInlineElement(md.Element element) {
  switch (element.tag) {
    case 'em':
      return [MarkflowInlineEmphasis(_parseInlineNodes(element.children ?? []))];
    case 'strong':
      return [MarkflowInlineStrong(_parseInlineNodes(element.children ?? []))];
    case 'del':
    case 's':
      return [
        MarkflowInlineStrikethrough(
          _parseInlineNodes(element.children ?? []),
        )
      ];
    case 'code':
      return [MarkflowInlineCode(element.textContent)];
    case 'a':
      return [
        MarkflowInlineLink(
          destination: element.attributes['href'] ?? '',
          title: element.attributes['title'],
          children: _parseInlineNodes(element.children ?? const []),
        )
      ];
    case 'img':
      return [
        MarkflowInlineImage(
          destination: element.attributes['src'] ?? '',
          title: element.attributes['title'],
          altText: element.attributes['alt'] ?? '',
        )
      ];
    case 'br':
      return [const MarkflowInlineHardBreak()];
    default:
      if (element.children != null && element.children!.isNotEmpty) {
        return _parseInlineNodes(element.children!);
      }
      if (element.textContent.isNotEmpty) {
        return [MarkflowInlineText(element.textContent)];
      }
  }
  return const [];
}

String _trimTrailingNewline(String text) {
  if (text.endsWith('\n')) {
    return text.substring(0, text.length - 1);
  }
  return text;
}

bool _isHeadingTag(String tag) {
  return tag == 'h1' ||
      tag == 'h2' ||
      tag == 'h3' ||
      tag == 'h4' ||
      tag == 'h5' ||
      tag == 'h6';
}

List<String> _splitMarkdownIntoChunks(String markdown) {
  final lines = markdown.split('\n');
  final chunks = <String>[];
  final buffer = <String>[];
  String? fence;

  for (final line in lines) {
    final trimmed = line.trimRight();
    final fenceMatch = RegExp(r'^(```+|~~~+)').firstMatch(trimmed);
    if (fenceMatch != null) {
      final marker = fenceMatch.group(1)!;
      if (fence == null) {
        fence = marker;
      } else if (trimmed.startsWith(fence)) {
        fence = null;
      }
      buffer.add(line);
      continue;
    }

    if (fence == null && trimmed.isEmpty) {
      if (buffer.isNotEmpty) {
        chunks.add(buffer.join('\n'));
        buffer.clear();
      }
      continue;
    }
    buffer.add(line);
  }

  if (buffer.isNotEmpty) {
    chunks.add(buffer.join('\n'));
  }
  return chunks;
}

MarkflowCalloutBlock? _parseCallout(
  List<MarkflowBlock> children,
  MarkflowBlockIdGenerator idGenerator,
) {
  if (children.isEmpty) {
    return null;
  }
  final first = children.first;
  if (first is! MarkflowParagraphBlock) {
    return null;
  }
  final text = first.plainText.trimLeft();
  final match = RegExp(r'^\[!(\w+)\]\s*(.*)$').firstMatch(text);
  if (match == null) {
    return null;
  }
  final rawVariant = match.group(1)?.toLowerCase();
  final variant = _calloutVariantFromString(rawVariant);
  if (variant == null) {
    return null;
  }
  final title = match.group(2)?.trim();
  final remaining =
      children.length > 1 ? children.sublist(1) : <MarkflowBlock>[];
  return MarkflowCalloutBlock(
    id: idGenerator.nextId(),
    variant: variant,
    title: title != null && title.isNotEmpty ? title : null,
    children: remaining,
  );
}

MarkflowCalloutVariant? _calloutVariantFromString(String? value) {
  switch (value) {
    case 'info':
      return MarkflowCalloutVariant.info;
    case 'warning':
      return MarkflowCalloutVariant.warning;
    case 'tip':
      return MarkflowCalloutVariant.tip;
    case 'note':
      return MarkflowCalloutVariant.note;
  }
  return null;
}
