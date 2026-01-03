/// Toolbar widgets and action contracts for the editor.
import 'package:flutter/material.dart';

import 'markflow_theme.dart';

/// Callback bundle used by toolbar widgets.
class MarkflowToolbarActions {
  const MarkflowToolbarActions({
    required this.onBold,
    required this.onItalic,
    required this.onStrikethrough,
    required this.onCode,
    required this.onLink,
    required this.onImage,
    required this.onBlockQuote,
    required this.onCodeBlock,
    required this.onHorizontalRule,
    required this.onUnorderedList,
    required this.onOrderedList,
    required this.onTaskList,
    required this.onHeading1,
    required this.onHeading2,
    required this.onParagraph,
  });

  final void Function() onBold;
  final void Function() onItalic;
  final void Function() onStrikethrough;
  final void Function() onCode;
  final void Function() onLink;
  final void Function() onImage;
  final void Function() onBlockQuote;
  final void Function() onCodeBlock;
  final void Function() onHorizontalRule;
  final void Function() onUnorderedList;
  final void Function() onOrderedList;
  final void Function() onTaskList;
  final void Function() onHeading1;
  final void Function() onHeading2;
  final void Function() onParagraph;
}

/// Builder for custom toolbar widgets.
typedef MarkflowToolbarBuilder =
    Widget Function(BuildContext context, MarkflowToolbarActions actions);

/// Default toolbar widget rendered by [MarkflowEditor].
class MarkflowToolbar extends StatelessWidget {
  const MarkflowToolbar({
    super.key,
    required this.actions,
    this.theme,
  });

  final MarkflowToolbarActions actions;
  final MarkflowThemeData? theme;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(8),
      color: const Color(0xFFFFFFFF),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _toolbarButton(
              icon: Icons.format_bold,
              tooltip: 'Bold',
              onPressed: actions.onBold,
            ),
            _toolbarButton(
              icon: Icons.format_italic,
              tooltip: 'Italic',
              onPressed: actions.onItalic,
            ),
            _toolbarButton(
              icon: Icons.strikethrough_s,
              tooltip: 'Strikethrough',
              onPressed: actions.onStrikethrough,
            ),
            _toolbarButton(
              icon: Icons.code,
              tooltip: 'Code',
              onPressed: actions.onCode,
            ),
            _toolbarButton(
              icon: Icons.link,
              tooltip: 'Link',
              onPressed: actions.onLink,
            ),
            _toolbarButton(
              icon: Icons.image_outlined,
              tooltip: 'Image',
              onPressed: actions.onImage,
            ),
            _toolbarButton(
              icon: Icons.format_quote,
              tooltip: 'Blockquote',
              onPressed: actions.onBlockQuote,
            ),
            _toolbarButton(
              icon: Icons.view_agenda,
              tooltip: 'Code Block',
              onPressed: actions.onCodeBlock,
            ),
            _toolbarButton(
              icon: Icons.horizontal_rule,
              tooltip: 'Horizontal Rule',
              onPressed: actions.onHorizontalRule,
            ),
            _toolbarButton(
              icon: Icons.format_list_bulleted,
              tooltip: 'Unordered List',
              onPressed: actions.onUnorderedList,
            ),
            _toolbarButton(
              icon: Icons.format_list_numbered,
              tooltip: 'Ordered List',
              onPressed: actions.onOrderedList,
            ),
            _toolbarButton(
              icon: Icons.check_box,
              tooltip: 'Task List',
              onPressed: actions.onTaskList,
            ),
            _toolbarButton(
              icon: Icons.title,
              tooltip: 'Heading 1',
              onPressed: actions.onHeading1,
            ),
            _toolbarButton(
              icon: Icons.title_outlined,
              tooltip: 'Heading 2',
              onPressed: actions.onHeading2,
            ),
            _toolbarButton(
              icon: Icons.short_text,
              tooltip: 'Paragraph',
              onPressed: actions.onParagraph,
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolbarButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: IconButton(
          icon: Icon(icon),
          iconSize: 18,
          splashRadius: 20,
          onPressed: onPressed,
        ),
      ),
    );
  }
}
