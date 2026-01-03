/// Internal JSON persistence codec for schema evolution.
import 'markflow_block.dart';
import 'markflow_document.dart';
import 'markflow_id.dart';
import 'markflow_inline.dart';

/// Thrown when decoding invalid or unsupported persistence payloads.
class MarkflowPersistenceException implements Exception {
  MarkflowPersistenceException(this.message);

  final String message;

  @override
  String toString() => 'MarkflowPersistenceException: $message';
}

/// Versioned JSON codec for Markflow documents.
class MarkflowPersistenceCodec {
  /// Current persistence schema version.
  static const int currentVersion = 1;

  /// Encode a document into a JSON-friendly map.
  static Map<String, Object?> encode(MarkflowDocument document) {
    return {
      'version': currentVersion,
      'blocks': document.blocks.map(_encodeBlock).toList(),
    };
  }

  /// Decode a document from a JSON-friendly map.
  static MarkflowDocument decode(Map<String, Object?> data) {
    final version = data['version'];
    if (version != currentVersion) {
      throw MarkflowPersistenceException(
        'Unsupported persistence version: $version',
      );
    }
    final blocksRaw = data['blocks'];
    if (blocksRaw is! List) {
      throw MarkflowPersistenceException('Invalid blocks payload.');
    }
    final blocks = blocksRaw
        .map((entry) => _decodeBlock(Map<String, Object?>.from(entry as Map)))
        .toList();
    return MarkflowDocument.fromBlocks(blocks);
  }

  static Map<String, Object?> _encodeBlock(MarkflowBlock block) {
    if (block is MarkflowParagraphBlock) {
      return {
        'type': 'paragraph',
        'id': block.id.value,
        'inline': block.inline.map(_encodeInline).toList(),
      };
    }
    if (block is MarkflowHeadingBlock) {
      return {
        'type': 'heading',
        'id': block.id.value,
        'level': block.level,
        'inline': block.inline.map(_encodeInline).toList(),
      };
    }
    if (block is MarkflowBlockQuoteBlock) {
      return {
        'type': 'blockquote',
        'id': block.id.value,
        'children': block.children.map(_encodeBlock).toList(),
      };
    }
    if (block is MarkflowCalloutBlock) {
      return {
        'type': 'callout',
        'id': block.id.value,
        'variant': block.variant.name,
        'title': block.title,
        'children': block.children.map(_encodeBlock).toList(),
      };
    }
    if (block is MarkflowListBlock) {
      return {
        'type': 'list',
        'id': block.id.value,
        'ordered': block.ordered,
        'start': block.start,
        'tight': block.tight,
        'items': block.items.map(_encodeBlock).toList(),
      };
    }
    if (block is MarkflowListItemBlock) {
      return {
        'type': 'listItem',
        'id': block.id.value,
        'taskState': block.taskState?.name,
        'children': block.children.map(_encodeBlock).toList(),
      };
    }
    if (block is MarkflowCodeBlock) {
      return {
        'type': 'codeBlock',
        'id': block.id.value,
        'code': block.code,
        'info': block.info,
        'fenced': block.fenced,
      };
    }
    if (block is MarkflowThematicBreakBlock) {
      return {
        'type': 'thematicBreak',
        'id': block.id.value,
      };
    }
    if (block is MarkflowCustomBlock) {
      return {
        'type': 'custom',
        'id': block.id.value,
        'markdown': block.markdown,
        'label': block.debugLabel,
      };
    }
    throw MarkflowPersistenceException(
      'Unknown block type: ${block.runtimeType}',
    );
  }

  static MarkflowBlock _decodeBlock(Map<String, Object?> data) {
    final type = data['type'];
    final id = MarkflowBlockId((data['id'] as String?) ?? '');
    switch (type) {
      case 'paragraph':
        return MarkflowParagraphBlock(
          id: id,
          inline: _decodeInlineList(data['inline']),
        );
      case 'heading':
        return MarkflowHeadingBlock(
          id: id,
          level: (data['level'] as int?) ?? 1,
          inline: _decodeInlineList(data['inline']),
        );
      case 'blockquote':
        return MarkflowBlockQuoteBlock(
          id: id,
          children: _decodeBlocks(data['children']),
        );
      case 'callout':
        return MarkflowCalloutBlock(
          id: id,
          variant: _decodeCalloutVariant(data['variant'] as String?),
          title: data['title'] as String?,
          children: _decodeBlocks(data['children']),
        );
      case 'list':
        return MarkflowListBlock(
          id: id,
          ordered: (data['ordered'] as bool?) ?? false,
          start: data['start'] as int?,
          tight: (data['tight'] as bool?) ?? false,
          items: _decodeBlocks(data['items'])
              .whereType<MarkflowListItemBlock>()
              .toList(),
        );
      case 'listItem':
        return MarkflowListItemBlock(
          id: id,
          taskState: _decodeTaskState(data['taskState'] as String?),
          children: _decodeBlocks(data['children']),
        );
      case 'codeBlock':
        return MarkflowCodeBlock(
          id: id,
          code: (data['code'] as String?) ?? '',
          info: data['info'] as String?,
          fenced: (data['fenced'] as bool?) ?? true,
        );
      case 'thematicBreak':
        return MarkflowThematicBreakBlock(id: id);
      case 'custom':
        return MarkflowCustomBlock(
          id: id,
          markdown: (data['markdown'] as String?) ?? '',
          debugLabel: data['label'] as String?,
        );
    }
    throw MarkflowPersistenceException('Unknown block type: $type');
  }

  static List<MarkflowBlock> _decodeBlocks(Object? data) {
    if (data is! List) {
      return const [];
    }
    return data
        .map((entry) => _decodeBlock(Map<String, Object?>.from(entry as Map)))
        .toList();
  }

  static Map<String, Object?> _encodeInline(MarkflowInlineNode node) {
    if (node is MarkflowInlineText) {
      return {'type': 'text', 'text': node.text};
    }
    if (node is MarkflowInlineEmphasis) {
      return {
        'type': 'emphasis',
        'children': node.children.map(_encodeInline).toList(),
      };
    }
    if (node is MarkflowInlineStrong) {
      return {
        'type': 'strong',
        'children': node.children.map(_encodeInline).toList(),
      };
    }
    if (node is MarkflowInlineStrikethrough) {
      return {
        'type': 'strikethrough',
        'children': node.children.map(_encodeInline).toList(),
      };
    }
    if (node is MarkflowInlineCode) {
      return {'type': 'code', 'code': node.code};
    }
    if (node is MarkflowInlineLink) {
      return {
        'type': 'link',
        'destination': node.destination,
        'title': node.title,
        'children': node.children.map(_encodeInline).toList(),
      };
    }
    if (node is MarkflowInlineImage) {
      return {
        'type': 'image',
        'destination': node.destination,
        'title': node.title,
        'altText': node.altText,
      };
    }
    if (node is MarkflowInlineSoftBreak) {
      return {'type': 'softBreak'};
    }
    if (node is MarkflowInlineHardBreak) {
      return {'type': 'hardBreak'};
    }
    throw MarkflowPersistenceException(
      'Unknown inline type: ${node.runtimeType}',
    );
  }

  static List<MarkflowInlineNode> _decodeInlineList(Object? data) {
    if (data is! List) {
      return const [];
    }
    return data
        .map((entry) => _decodeInline(Map<String, Object?>.from(entry as Map)))
        .toList();
  }

  static MarkflowInlineNode _decodeInline(Map<String, Object?> data) {
    final type = data['type'];
    switch (type) {
      case 'text':
        return MarkflowInlineText((data['text'] as String?) ?? '');
      case 'emphasis':
        return MarkflowInlineEmphasis(_decodeInlineList(data['children']));
      case 'strong':
        return MarkflowInlineStrong(_decodeInlineList(data['children']));
      case 'strikethrough':
        return MarkflowInlineStrikethrough(
          _decodeInlineList(data['children']),
        );
      case 'code':
        return MarkflowInlineCode((data['code'] as String?) ?? '');
      case 'link':
        return MarkflowInlineLink(
          destination: (data['destination'] as String?) ?? '',
          title: data['title'] as String?,
          children: _decodeInlineList(data['children']),
        );
      case 'image':
        return MarkflowInlineImage(
          destination: (data['destination'] as String?) ?? '',
          title: data['title'] as String?,
          altText: (data['altText'] as String?) ?? '',
        );
      case 'softBreak':
        return const MarkflowInlineSoftBreak();
      case 'hardBreak':
        return const MarkflowInlineHardBreak();
    }
    throw MarkflowPersistenceException('Unknown inline type: $type');
  }

  static MarkflowTaskState? _decodeTaskState(String? value) {
    switch (value) {
      case 'checked':
        return MarkflowTaskState.checked;
      case 'unchecked':
        return MarkflowTaskState.unchecked;
    }
    return null;
  }

  static MarkflowCalloutVariant _decodeCalloutVariant(String? value) {
    switch (value) {
      case 'warning':
        return MarkflowCalloutVariant.warning;
      case 'tip':
        return MarkflowCalloutVariant.tip;
      case 'note':
        return MarkflowCalloutVariant.note;
    }
    return MarkflowCalloutVariant.info;
  }
}
