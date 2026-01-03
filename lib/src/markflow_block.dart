/// Block-level node definitions for the document model.
import 'markflow_id.dart';
import 'markflow_inline.dart';

/// Supported block types within a document.
enum MarkflowBlockKind {
  paragraph,
  heading,
  blockQuote,
  callout,
  list,
  listItem,
  codeBlock,
  thematicBreak,
  custom,
}

/// Base class for all block nodes.
abstract class MarkflowBlock {
  MarkflowBlock({required this.id, required this.kind});

  final MarkflowBlockId id;
  final MarkflowBlockKind kind;

  /// Returns a deep copy of the block.
  MarkflowBlock clone();

  /// Debug serialization for tests and diagnostics.
  Map<String, Object?> toDebugJson();
}

/// Base class for blocks containing inline content.
abstract class MarkflowTextBlock extends MarkflowBlock {
  MarkflowTextBlock({
    required super.id,
    required super.kind,
    required List<MarkflowInlineNode> inline,
  }) : inline = List.unmodifiable(inline);

  /// Inline content for this block.
  final List<MarkflowInlineNode> inline;

  /// Plain text representation of the inline content.
  String get plainText => inlinePlainText(inline);

  /// Returns a copy with updated values.
  MarkflowTextBlock copyWith({
    MarkflowBlockId? id,
    List<MarkflowInlineNode>? inline,
  });
}

/// Paragraph block.
class MarkflowParagraphBlock extends MarkflowTextBlock {
  MarkflowParagraphBlock({
    required super.id,
    List<MarkflowInlineNode> inline = const [],
  }) : super(kind: MarkflowBlockKind.paragraph, inline: inline);

  @override
  MarkflowParagraphBlock copyWith({
    MarkflowBlockId? id,
    List<MarkflowInlineNode>? inline,
  }) {
    return MarkflowParagraphBlock(
      id: id ?? this.id,
      inline: inline ?? this.inline,
    );
  }

  @override
  MarkflowParagraphBlock clone() => MarkflowParagraphBlock(
        id: id,
        inline: cloneInlineNodes(inline),
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'paragraph',
        'id': id.value,
        'inline': inline.map((node) => node.toDebugJson()).toList(),
      };
}

/// Heading block with a level from 1 to 6.
class MarkflowHeadingBlock extends MarkflowTextBlock {
  MarkflowHeadingBlock({
    required super.id,
    required this.level,
    List<MarkflowInlineNode> inline = const [],
  })  : assert(level >= 1 && level <= 6),
        super(kind: MarkflowBlockKind.heading, inline: inline);

  /// Heading level.
  final int level;

  @override
  MarkflowHeadingBlock copyWith({
    MarkflowBlockId? id,
    int? level,
    List<MarkflowInlineNode>? inline,
  }) {
    return MarkflowHeadingBlock(
      id: id ?? this.id,
      level: level ?? this.level,
      inline: inline ?? this.inline,
    );
  }

  @override
  MarkflowHeadingBlock clone() => MarkflowHeadingBlock(
        id: id,
        level: level,
        inline: cloneInlineNodes(inline),
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'heading',
        'id': id.value,
        'level': level,
        'inline': inline.map((node) => node.toDebugJson()).toList(),
      };
}

/// Blockquote container block.
class MarkflowBlockQuoteBlock extends MarkflowBlock {
  MarkflowBlockQuoteBlock({
    required super.id,
    List<MarkflowBlock> children = const [],
  })  : children = List.unmodifiable(children),
        super(kind: MarkflowBlockKind.blockQuote);

  /// Nested blocks inside the blockquote.
  final List<MarkflowBlock> children;

  @override
  MarkflowBlockQuoteBlock clone() => MarkflowBlockQuoteBlock(
        id: id,
        children: cloneBlocks(children),
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'blockquote',
        'id': id.value,
        'children': children.map((block) => block.toDebugJson()).toList(),
      };
}

/// Callout variants supported by Markdown parsing.
enum MarkflowCalloutVariant { info, warning, tip, note }

/// Callout block with a variant and optional title.
class MarkflowCalloutBlock extends MarkflowBlock {
  MarkflowCalloutBlock({
    required super.id,
    required this.variant,
    this.title,
    List<MarkflowBlock> children = const [],
  })  : children = List.unmodifiable(children),
        super(kind: MarkflowBlockKind.callout);

  /// Variant label for styling.
  final MarkflowCalloutVariant variant;

  /// Optional callout title.
  final String? title;

  /// Callout body blocks.
  final List<MarkflowBlock> children;

  @override
  MarkflowCalloutBlock clone() => MarkflowCalloutBlock(
        id: id,
        variant: variant,
        title: title,
        children: cloneBlocks(children),
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'callout',
        'id': id.value,
        'variant': variant.name,
        'title': title,
        'children': children.map((block) => block.toDebugJson()).toList(),
      };
}

/// List container block.
class MarkflowListBlock extends MarkflowBlock {
  MarkflowListBlock({
    required super.id,
    required this.ordered,
    this.start,
    this.tight = false,
    List<MarkflowListItemBlock> items = const [],
  })  : items = List.unmodifiable(items),
        super(kind: MarkflowBlockKind.list);

  /// True for ordered lists.
  final bool ordered;

  /// Optional starting number for ordered lists.
  final int? start;

  /// Whether the list is tight (no blank lines).
  final bool tight;

  /// List items.
  final List<MarkflowListItemBlock> items;

  MarkflowListBlock copyWith({
    MarkflowBlockId? id,
    bool? ordered,
    int? start,
    bool? tight,
    List<MarkflowListItemBlock>? items,
  }) {
    return MarkflowListBlock(
      id: id ?? this.id,
      ordered: ordered ?? this.ordered,
      start: start ?? this.start,
      tight: tight ?? this.tight,
      items: items ?? this.items,
    );
  }

  @override
  MarkflowListBlock clone() => MarkflowListBlock(
        id: id,
        ordered: ordered,
        start: start,
        tight: tight,
        items: items.map((item) => item.clone()).toList(),
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'list',
        'id': id.value,
        'ordered': ordered,
        'start': start,
        'tight': tight,
        'items': items.map((item) => item.toDebugJson()).toList(),
      };
}

/// List item containing nested blocks.
class MarkflowListItemBlock extends MarkflowBlock {
  MarkflowListItemBlock({
    required super.id,
    List<MarkflowBlock> children = const [],
    this.taskState,
  })  : children = List.unmodifiable(children),
        super(kind: MarkflowBlockKind.listItem);

  /// Item body blocks.
  final List<MarkflowBlock> children;

  /// Optional task state for checklists.
  final MarkflowTaskState? taskState;

  MarkflowListItemBlock copyWith({
    MarkflowBlockId? id,
    List<MarkflowBlock>? children,
    MarkflowTaskState? taskState,
  }) {
    return MarkflowListItemBlock(
      id: id ?? this.id,
      children: children ?? this.children,
      taskState: taskState ?? this.taskState,
    );
  }

  @override
  MarkflowListItemBlock clone() => MarkflowListItemBlock(
        id: id,
        children: cloneBlocks(children),
        taskState: taskState,
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'listItem',
        'id': id.value,
        'taskState': taskState?.name,
        'children': children.map((block) => block.toDebugJson()).toList(),
      };
}

/// Task list state for checklist items.
enum MarkflowTaskState { unchecked, checked }

/// Fenced or indented code block.
class MarkflowCodeBlock extends MarkflowBlock {
  MarkflowCodeBlock({
    required super.id,
    required this.code,
    this.info,
    this.fenced = true,
  }) : super(kind: MarkflowBlockKind.codeBlock);

  /// Code content.
  final String code;

  /// Optional language identifier.
  final String? info;

  /// Whether the block is fenced.
  final bool fenced;

  @override
  MarkflowCodeBlock clone() => MarkflowCodeBlock(
        id: id,
        code: code,
        info: info,
        fenced: fenced,
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'codeBlock',
        'id': id.value,
        'code': code,
        'info': info,
        'fenced': fenced,
      };
}

/// Horizontal rule (thematic break).
class MarkflowThematicBreakBlock extends MarkflowBlock {
  MarkflowThematicBreakBlock({required super.id})
      : super(kind: MarkflowBlockKind.thematicBreak);

  @override
  MarkflowThematicBreakBlock clone() => MarkflowThematicBreakBlock(id: id);

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'thematicBreak',
        'id': id.value,
      };
}

/// Custom block with raw Markdown payload.
class MarkflowCustomBlock extends MarkflowBlock {
  MarkflowCustomBlock({
    required super.id,
    required this.markdown,
    this.debugLabel,
  }) : super(kind: MarkflowBlockKind.custom);

  /// Markdown payload for custom rendering.
  final String markdown;

  /// Optional label for diagnostics or theming.
  final String? debugLabel;

  @override
  MarkflowCustomBlock clone() => MarkflowCustomBlock(
        id: id,
        markdown: markdown,
        debugLabel: debugLabel,
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'custom',
        'id': id.value,
        'label': debugLabel,
        'markdown': markdown,
      };
}

/// Clone a list of blocks.
List<MarkflowBlock> cloneBlocks(List<MarkflowBlock> blocks) {
  return blocks.map((block) => block.clone()).toList();
}
