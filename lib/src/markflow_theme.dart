/// Theme configuration and rendering hooks for markflow widgets.
import 'package:flutter/widgets.dart';

import 'markflow_block.dart';
import 'markflow_inline.dart';

/// Custom block renderer override.
typedef MarkflowBlockRenderer = Widget? Function(
  BuildContext context,
  MarkflowBlock block,
  MarkflowRenderContext renderContext,
);

/// Custom inline renderer override.
typedef MarkflowInlineRenderer = InlineSpan? Function(
  BuildContext context,
  MarkflowInlineNode node,
  TextStyle baseStyle,
);

/// Builder for inline image rendering.
typedef MarkflowInlineImageBuilder = Widget Function(
  BuildContext context,
  MarkflowInlineImage image,
);

/// Optional syntax highlighting builder for code blocks.
typedef MarkflowCodeHighlighter = TextSpan Function(
  String code,
  String? language,
  TextStyle baseStyle,
);

/// Style configuration for callout blocks.
class MarkflowCalloutStyle {
  const MarkflowCalloutStyle({
    this.backgroundColor,
    this.borderColor,
    this.titleStyle,
    this.padding = const EdgeInsets.all(12),
  });

  final Color? backgroundColor;
  final Color? borderColor;
  final TextStyle? titleStyle;
  final EdgeInsets padding;
}

/// Theme data for callout variants.
class MarkflowCalloutThemeData {
  const MarkflowCalloutThemeData({
    this.styles = const {
      MarkflowCalloutVariant.info: MarkflowCalloutStyle(
        backgroundColor: Color(0xFFE8F1FF),
        borderColor: Color(0xFF3B82F6),
      ),
      MarkflowCalloutVariant.warning: MarkflowCalloutStyle(
        backgroundColor: Color(0xFFFFF4E5),
        borderColor: Color(0xFFF59E0B),
      ),
      MarkflowCalloutVariant.tip: MarkflowCalloutStyle(
        backgroundColor: Color(0xFFEAFBEF),
        borderColor: Color(0xFF10B981),
      ),
      MarkflowCalloutVariant.note: MarkflowCalloutStyle(
        backgroundColor: Color(0xFFF5F5F5),
        borderColor: Color(0xFF9CA3AF),
      ),
    },
  });

  final Map<MarkflowCalloutVariant, MarkflowCalloutStyle> styles;

  /// Lookup a style by variant.
  MarkflowCalloutStyle? styleFor(MarkflowCalloutVariant variant) {
    return styles[variant];
  }
}

/// Context passed to custom block renderers.
class MarkflowRenderContext {
  const MarkflowRenderContext({
    required this.isActive,
    required this.listDepth,
    required this.blockQuoteDepth,
    this.list,
    this.listItem,
    this.listIndex = 0,
  });

  final bool isActive;
  final int listDepth;
  final int blockQuoteDepth;
  final MarkflowListBlock? list;
  final MarkflowListItemBlock? listItem;
  final int listIndex;
}

/// Theme data for markflow rendering.
class MarkflowThemeData {
  const MarkflowThemeData({
    this.paragraphStyle,
    this.headingStyle,
    this.codeStyle,
    this.blockQuoteStyle,
    this.linkStyle,
    this.emphasisStyle,
    this.strongStyle,
    this.strikethroughStyle,
    this.blockSpacing = 12,
    this.listIndent = 20,
    this.blockQuoteIndent = 12,
    this.blockQuoteBorderColor,
    this.codeBackgroundColor,
    this.thematicBreakColor,
    this.blockRenderer,
    this.inlineRenderer,
    this.imageBuilder,
    this.calloutTheme = const MarkflowCalloutThemeData(),
    this.codeHighlighter,
  });

  /// Base paragraph text style.
  final TextStyle? paragraphStyle;

  /// Heading style override.
  final TextStyle? headingStyle;

  /// Inline code style override.
  final TextStyle? codeStyle;

  /// Blockquote text style override.
  final TextStyle? blockQuoteStyle;

  /// Link text style override.
  final TextStyle? linkStyle;

  /// Emphasis text style override.
  final TextStyle? emphasisStyle;

  /// Strong text style override.
  final TextStyle? strongStyle;

  /// Strikethrough text style override.
  final TextStyle? strikethroughStyle;

  /// Vertical spacing between blocks.
  final double blockSpacing;

  /// Horizontal indent applied to list content.
  final double listIndent;

  /// Horizontal indent applied to blockquotes and callouts.
  final double blockQuoteIndent;

  /// Border color for blockquotes.
  final Color? blockQuoteBorderColor;

  /// Background color for code blocks.
  final Color? codeBackgroundColor;

  /// Color for horizontal rules.
  final Color? thematicBreakColor;

  /// Optional block renderer override.
  final MarkflowBlockRenderer? blockRenderer;

  /// Optional inline renderer override.
  final MarkflowInlineRenderer? inlineRenderer;

  /// Optional inline image builder.
  final MarkflowInlineImageBuilder? imageBuilder;

  /// Callout theme data.
  final MarkflowCalloutThemeData? calloutTheme;

  /// Optional syntax highlighter for code blocks.
  final MarkflowCodeHighlighter? codeHighlighter;
}
