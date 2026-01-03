/// Serialize document and inline nodes to Markdown.
import '../markflow_block.dart';
import '../markflow_document.dart';
import '../markflow_inline.dart';
import '../markdown_normalization.dart';

/// Serialize a document to normalized Markdown.
String serializeDocumentToMarkdown(MarkflowDocument document) {
  final content = _serializeBlocks(document.blocks);
  return normalizeMarkdown(content);
}

/// Serialize inline nodes to Markdown.
String serializeInlineNodes(List<MarkflowInlineNode> nodes) {
  return _serializeInline(nodes);
}

String _serializeBlocks(List<MarkflowBlock> blocks) {
  if (blocks.isEmpty) {
    return '';
  }

  final buffer = StringBuffer();
  for (var i = 0; i < blocks.length; i++) {
    buffer.write(_serializeBlock(blocks[i]));
    if (i != blocks.length - 1) {
      buffer.write('\n\n');
    }
  }
  return buffer.toString();
}

String _serializeBlock(MarkflowBlock block) {
  if (block is MarkflowParagraphBlock) {
    return _serializeInline(block.inline);
  }
  if (block is MarkflowHeadingBlock) {
    return '${'#' * block.level} ${_serializeInline(block.inline)}';
  }
  if (block is MarkflowBlockQuoteBlock) {
    final content = _serializeBlocks(block.children);
    return _prefixLines(content, '> ');
  }
  if (block is MarkflowCalloutBlock) {
    return _serializeCallout(block);
  }
  if (block is MarkflowListBlock) {
    return _serializeList(block);
  }
  if (block is MarkflowCodeBlock) {
    return _serializeCodeBlock(block);
  }
  if (block is MarkflowThematicBreakBlock) {
    return '---';
  }
  if (block is MarkflowCustomBlock) {
    return block.markdown;
  }
  if (block is MarkflowListItemBlock) {
    return _serializeBlocks(block.children);
  }
  return '';
}

String _serializeCallout(MarkflowCalloutBlock block) {
  final title = block.title;
  final label = _calloutLabel(block.variant);
  final header = title == null || title.isEmpty ? '[!$label]' : '[!$label] $title';
  if (block.children.isEmpty) {
    return _prefixLines(header, '> ');
  }
  final content = _serializeBlocks(block.children);
  return _prefixLines('$header\n\n$content', '> ');
}

String _calloutLabel(MarkflowCalloutVariant variant) {
  switch (variant) {
    case MarkflowCalloutVariant.info:
      return 'INFO';
    case MarkflowCalloutVariant.warning:
      return 'WARNING';
    case MarkflowCalloutVariant.tip:
      return 'TIP';
    case MarkflowCalloutVariant.note:
      return 'NOTE';
  }
}

String _serializeList(MarkflowListBlock block) {
  final buffer = StringBuffer();
  for (var i = 0; i < block.items.length; i++) {
    final item = block.items[i];
    final marker = _listMarker(block, item);
    final body = _serializeListItemBody(item, block.tight);
    buffer.write(_prefixListItem(body, marker));
    if (i != block.items.length - 1) {
      buffer.write(block.tight ? '\n' : '\n\n');
    }
  }
  return buffer.toString();
}

String _listMarker(MarkflowListBlock block, MarkflowListItemBlock item) {
  final base = block.ordered ? '1.' : '-';
  final task = item.taskState;
  if (task == null) {
    return base;
  }
  final mark = task == MarkflowTaskState.checked ? '[x]' : '[ ]';
  return '$base $mark';
}

String _serializeListItemBody(MarkflowListItemBlock item, bool tight) {
  final children = item.children;
  if (tight &&
      children.length == 1 &&
      children.first is MarkflowParagraphBlock) {
    final paragraph = children.first as MarkflowParagraphBlock;
    return _serializeInline(paragraph.inline);
  }
  return _serializeBlocks(children);
}

String _serializeCodeBlock(MarkflowCodeBlock block) {
  final buffer = StringBuffer();
  final info = block.info;
  if (info != null && info.isNotEmpty) {
    buffer.write('```$info');
  } else {
    buffer.write('```');
  }
  buffer.write('\n');
  if (block.code.isNotEmpty) {
    buffer.write(block.code);
    if (!block.code.endsWith('\n')) {
      buffer.write('\n');
    }
  }
  buffer.write('```');
  return buffer.toString();
}

String _serializeInline(List<MarkflowInlineNode> nodes) {
  final buffer = StringBuffer();
  for (final node in nodes) {
    buffer.write(_serializeInlineNode(node));
  }
  return buffer.toString();
}

String _serializeInlineNode(MarkflowInlineNode node) {
  if (node is MarkflowInlineText) {
    return node.text;
  }
  if (node is MarkflowInlineEmphasis) {
    return '*${_serializeInline(node.children)}*';
  }
  if (node is MarkflowInlineStrong) {
    return '**${_serializeInline(node.children)}**';
  }
  if (node is MarkflowInlineStrikethrough) {
    return '~~${_serializeInline(node.children)}~~';
  }
  if (node is MarkflowInlineCode) {
    return _wrapInlineCode(node.code);
  }
  if (node is MarkflowInlineLink) {
    final title = node.title;
    final titlePart =
        title == null ? '' : ' "${title.replaceAll('"', '\\"')}"';
    return '[${_serializeInline(node.children)}](${node.destination}$titlePart)';
  }
  if (node is MarkflowInlineImage) {
    final title = node.title;
    final titlePart =
        title == null ? '' : ' "${title.replaceAll('"', '\\"')}"';
    return '![${node.altText}](${node.destination}$titlePart)';
  }
  if (node is MarkflowInlineHardBreak) {
    return '  \n';
  }
  if (node is MarkflowInlineSoftBreak) {
    return '\n';
  }
  return '';
}

String _wrapInlineCode(String code) {
  final longest = _longestBacktickRun(code);
  final fence = '`' * (longest + 1);
  return '$fence$code$fence';
}

int _longestBacktickRun(String text) {
  var longest = 0;
  var current = 0;
  for (var i = 0; i < text.length; i++) {
    if (text[i] == '`') {
      current += 1;
      if (current > longest) {
        longest = current;
      }
    } else {
      current = 0;
    }
  }
  return longest;
}

String _prefixLines(String text, String prefix) {
  return text.split('\n').map((line) {
    if (line.isEmpty) {
      return prefix.trimRight();
    }
    return '$prefix$line';
  }).join('\n');
}

String _prefixListItem(String body, String marker) {
  final lines = body.split('\n');
  final indent = ' ' * (marker.length + 1);
  final buffer = StringBuffer();
  for (var i = 0; i < lines.length; i++) {
    if (i == 0) {
      buffer.write('$marker ${lines[i]}');
    } else {
      buffer.write('\n$indent${lines[i]}');
    }
  }
  return buffer.toString();
}
