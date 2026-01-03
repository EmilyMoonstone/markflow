/// Inline node model for text formatting and embeds.
enum MarkflowInlineKind {
  text,
  emphasis,
  strong,
  strikethrough,
  code,
  link,
  image,
  softBreak,
  hardBreak,
}

/// Base class for inline content nodes.
abstract class MarkflowInlineNode {
  const MarkflowInlineNode(this.kind);

  final MarkflowInlineKind kind;

  /// Returns a plain text representation.
  String toPlainText();

  /// Returns a deep copy of the node.
  MarkflowInlineNode clone();

  /// Debug serialization for tests and diagnostics.
  Map<String, Object?> toDebugJson();
}

/// Raw text span.
class MarkflowInlineText extends MarkflowInlineNode {
  const MarkflowInlineText(this.text) : super(MarkflowInlineKind.text);

  /// Text content.
  final String text;

  @override
  String toPlainText() => text;

  @override
  MarkflowInlineText clone() => MarkflowInlineText(text);

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'text',
        'text': text,
      };
}

/// Emphasis (italic) span.
class MarkflowInlineEmphasis extends MarkflowInlineNode {
  MarkflowInlineEmphasis(List<MarkflowInlineNode> children)
      : children = List.unmodifiable(children),
        super(MarkflowInlineKind.emphasis);

  /// Nested inline content.
  final List<MarkflowInlineNode> children;

  @override
  String toPlainText() => inlinePlainText(children);

  @override
  MarkflowInlineEmphasis clone() =>
      MarkflowInlineEmphasis(cloneInlineNodes(children));

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'emphasis',
        'children': children.map((node) => node.toDebugJson()).toList(),
      };
}

/// Strong (bold) span.
class MarkflowInlineStrong extends MarkflowInlineNode {
  MarkflowInlineStrong(List<MarkflowInlineNode> children)
      : children = List.unmodifiable(children),
        super(MarkflowInlineKind.strong);

  /// Nested inline content.
  final List<MarkflowInlineNode> children;

  @override
  String toPlainText() => inlinePlainText(children);

  @override
  MarkflowInlineStrong clone() =>
      MarkflowInlineStrong(cloneInlineNodes(children));

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'strong',
        'children': children.map((node) => node.toDebugJson()).toList(),
      };
}

/// Strikethrough span.
class MarkflowInlineStrikethrough extends MarkflowInlineNode {
  MarkflowInlineStrikethrough(List<MarkflowInlineNode> children)
      : children = List.unmodifiable(children),
        super(MarkflowInlineKind.strikethrough);

  /// Nested inline content.
  final List<MarkflowInlineNode> children;

  @override
  String toPlainText() => inlinePlainText(children);

  @override
  MarkflowInlineStrikethrough clone() =>
      MarkflowInlineStrikethrough(cloneInlineNodes(children));

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'strikethrough',
        'children': children.map((node) => node.toDebugJson()).toList(),
      };
}

/// Inline code span.
class MarkflowInlineCode extends MarkflowInlineNode {
  const MarkflowInlineCode(this.code) : super(MarkflowInlineKind.code);

  /// Code text content.
  final String code;

  @override
  String toPlainText() => code;

  @override
  MarkflowInlineCode clone() => MarkflowInlineCode(code);

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'code',
        'code': code,
      };
}

/// Inline link with destination and optional title.
class MarkflowInlineLink extends MarkflowInlineNode {
  MarkflowInlineLink({
    required this.destination,
    List<MarkflowInlineNode> children = const [],
    this.title,
  })  : children = List.unmodifiable(children),
        super(MarkflowInlineKind.link);

  /// Link destination URL.
  final String destination;

  /// Optional link title.
  final String? title;

  /// Link label content.
  final List<MarkflowInlineNode> children;

  @override
  String toPlainText() => inlinePlainText(children);

  @override
  MarkflowInlineLink clone() => MarkflowInlineLink(
        destination: destination,
        title: title,
        children: cloneInlineNodes(children),
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'link',
        'destination': destination,
        'title': title,
        'children': children.map((node) => node.toDebugJson()).toList(),
      };
}

/// Inline image reference.
class MarkflowInlineImage extends MarkflowInlineNode {
  const MarkflowInlineImage({
    required this.destination,
    this.title,
    this.altText = '',
  }) : super(MarkflowInlineKind.image);

  /// Image source URL.
  final String destination;

  /// Optional title text.
  final String? title;

  /// Alternative text.
  final String altText;

  @override
  String toPlainText() => altText;

  @override
  MarkflowInlineImage clone() => MarkflowInlineImage(
        destination: destination,
        title: title,
        altText: altText,
      );

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'image',
        'destination': destination,
        'title': title,
        'altText': altText,
      };
}

/// Soft line break (`\n`).
class MarkflowInlineSoftBreak extends MarkflowInlineNode {
  const MarkflowInlineSoftBreak() : super(MarkflowInlineKind.softBreak);

  @override
  String toPlainText() => '\n';

  @override
  MarkflowInlineSoftBreak clone() => const MarkflowInlineSoftBreak();

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'softBreak',
      };
}

/// Hard line break (rendered with two trailing spaces).
class MarkflowInlineHardBreak extends MarkflowInlineNode {
  const MarkflowInlineHardBreak() : super(MarkflowInlineKind.hardBreak);

  @override
  String toPlainText() => '\n';

  @override
  MarkflowInlineHardBreak clone() => const MarkflowInlineHardBreak();

  @override
  Map<String, Object?> toDebugJson() => {
        'type': 'hardBreak',
      };
}

/// Convenience helper for a plain text inline list.
List<MarkflowInlineNode> inlineFromPlainText(String text) {
  return [MarkflowInlineText(text)];
}

/// Concatenate inline nodes into plain text.
String inlinePlainText(List<MarkflowInlineNode> nodes) {
  return nodes.map((node) => node.toPlainText()).join();
}

/// Clone a list of inline nodes.
List<MarkflowInlineNode> cloneInlineNodes(List<MarkflowInlineNode> nodes) {
  return nodes.map((node) => node.clone()).toList();
}
