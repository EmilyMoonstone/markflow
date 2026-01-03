/// Editor widget with paragraph-level live preview and overlays.
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'markflow_block.dart';
import 'markflow_commands.dart';
import 'markflow_controller.dart';
import 'markflow_document.dart';
import 'markflow_id.dart';
import 'markflow_inline.dart';
import 'markflow_selection.dart';
import 'markflow_theme.dart';
import 'markflow_toolbar.dart';
import 'markdown/markdown_parser.dart';
import 'markdown/markdown_serializer.dart';

/// Controls when the toolbar is visible.
///
/// Use [always] to keep it pinned, [selection] to show only when text is
/// selected, or [hover] for desktop-style hover interactions.
enum MarkflowToolbarVisibility {
  always,
  selection,
  hover,
}

/// Placement of the toolbar relative to the editor.
///
/// [bubble] anchors to the active paragraph, while [top] and [bottom] dock
/// it above or below the scrollable document.
enum MarkflowToolbarDock {
  bubble,
  top,
  bottom,
}

/// Paragraph-level Markdown editor with live preview rendering.
///
/// The active paragraph remains editable Markdown text. All other blocks render
/// as rich text using the Markdown model, which keeps editing predictable while
/// still providing a readable document view.
///
/// The editor exposes hooks for mentions, images, and custom rendering while
/// keeping Markdown as the canonical input/output format.
class MarkflowEditor extends StatefulWidget {
  const MarkflowEditor({
    super.key,
    required this.controller,
    this.theme = const MarkflowThemeData(),
    this.onLinkTap,
    this.toolbarBuilder,
    this.onMentionTrigger,
    this.mentionTriggers = const ['@'],
    this.mentionSuggestions,
    this.mentionItemBuilder,
    this.onMentionTap,
    this.onMentionHover,
    this.mentionOverlayOffset = const Offset(0, 36),
    this.toolbarVisibility = MarkflowToolbarVisibility.always,
    this.toolbarDock = MarkflowToolbarDock.bubble,
    this.toolbarOffset = const Offset(0, -48),
    this.readOnly = false,
    this.previewOnly = false,
    this.enableSmartPaste = true,
    this.enableAutoPair = true,
    this.enableListIndent = true,
    this.onImageInsert,
  });

  /// The controller that owns the document, selection, and undo/redo history.
  final MarkflowController controller;

  /// Visual and rendering configuration for typography, spacing, and widgets.
  final MarkflowThemeData theme;

  /// Called when a rendered link is tapped.
  final void Function(String destination, String? title)? onLinkTap;

  /// Optional builder for providing a custom toolbar UI.
  final MarkflowToolbarBuilder? toolbarBuilder;

  /// Low-level mention hook invoked as the user types trigger characters.
  final void Function(MarkflowMentionRequest request)? onMentionTrigger;

  /// Characters that should trigger mention detection (e.g. `@`, `#`).
  final List<String> mentionTriggers;
  /// Resolves mention suggestions for the current mention request.
  final FutureOr<List<MarkflowMentionSuggestion>> Function(
    MarkflowMentionRequest request,
  )? mentionSuggestions;

  /// Custom widget for a mention suggestion row.
  final MarkflowMentionItemBuilder? mentionItemBuilder;

  /// Called when the user selects a mention suggestion.
  final void Function(MarkflowMentionSuggestion suggestion)? onMentionTap;

  /// Called when a suggestion is hovered (desktop/web).
  final void Function(MarkflowMentionSuggestion suggestion)? onMentionHover;

  /// Offset applied to the mention overlay from the active paragraph anchor.
  final Offset mentionOverlayOffset;
  /// Determines when the toolbar appears.
  final MarkflowToolbarVisibility toolbarVisibility;

  /// Determines where the toolbar is placed.
  final MarkflowToolbarDock toolbarDock;

  /// Offset for bubble toolbar positioning relative to the active paragraph.
  final Offset toolbarOffset;

  /// When true, disables editing and command execution.
  final bool readOnly;

  /// When true, disables editing and renders all blocks as preview text.
  final bool previewOnly;

  /// Enables smart paste helpers (URL auto-linking and list normalization).
  final bool enableSmartPaste;

  /// Enables auto-pair insertion for Markdown syntax.
  final bool enableAutoPair;

  /// Enables Tab/Shift+Tab indentation for list items on desktop/web.
  final bool enableListIndent;
  /// Called to insert an image at the current selection.
  ///
  /// Return a [MarkflowImagePayload] to insert Markdown image syntax or null
  /// to cancel.
  final Future<MarkflowImagePayload?> Function(
    MarkflowImageInsertRequest request,
  )? onImageInsert;

  @override
  State<MarkflowEditor> createState() => _MarkflowEditorState();
}

class _MarkflowEditorState extends State<MarkflowEditor> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final LayerLink _toolbarLink = LayerLink();

  OverlayEntry? _toolbarEntry;
  OverlayEntry? _mentionEntry;
  MarkflowBlockId? _activeBlockId;
  bool _isSyncing = false;
  String _lastTextValue = '';
  bool _isHoveringActiveBlock = false;
  int _mentionRequestToken = 0;
  MarkflowMentionRequest? _mentionRequest;
  List<MarkflowMentionSuggestion> _mentionResults = const [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChange);
    _textController.addListener(_handleTextControllerChange);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureToolbar());
  }

  @override
  void didUpdateWidget(MarkflowEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChange);
      widget.controller.addListener(_handleControllerChange);
      _syncActiveTextWithDocument();
    }
    if (oldWidget.toolbarBuilder != widget.toolbarBuilder ||
        oldWidget.theme != widget.theme ||
        oldWidget.toolbarDock != widget.toolbarDock ||
        oldWidget.toolbarVisibility != widget.toolbarVisibility ||
        oldWidget.readOnly != widget.readOnly ||
        oldWidget.previewOnly != widget.previewOnly) {
      _markToolbarNeedsBuild();
      if (widget.toolbarDock != MarkflowToolbarDock.bubble ||
          widget.readOnly ||
          widget.previewOnly) {
        _removeToolbar();
      }
      if (widget.previewOnly) {
        _activeBlockId = null;
      }
    }
    if (oldWidget.mentionSuggestions != widget.mentionSuggestions ||
        oldWidget.readOnly != widget.readOnly ||
        oldWidget.previewOnly != widget.previewOnly) {
      _removeMentionOverlay();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChange);
    _textController.dispose();
    _focusNode.dispose();
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _removeToolbar();
    _removeMentionOverlay();
    super.dispose();
  }

  void _handleControllerChange() {
    if (!mounted) {
      return;
    }
    _syncActiveTextWithDocument();
    _markToolbarNeedsBuild();
    setState(() {});
  }

  void _handleTextControllerChange() {
    if (_isSyncing) {
      return;
    }
    if (widget.previewOnly) {
      return;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    final block = widget.controller.document.findBlockById(activeId);
    if (block is! MarkflowTextBlock) {
      return;
    }

    final text = _textController.text;
    if (!widget.readOnly && text != _lastTextValue) {
      final inline = parseInlineMarkdown(
        text,
        config: widget.controller.markdownConfig,
      );
      widget.controller.applyCommand(
        ReplaceTextBlockCommand(blockId: activeId, inline: inline),
      );
      _lastTextValue = text;
    }

    final selection = _textController.selection;
    if (selection.isValid) {
      final anchor = MarkflowPosition(
        blockId: activeId,
        offset: selection.baseOffset,
      );
      final focus = MarkflowPosition(
        blockId: activeId,
        offset: selection.extentOffset,
      );
      widget.controller.setSelectionRange(anchor, focus);
      if (!widget.readOnly) {
        _maybeNotifyMention(text, selection, anchor, focus);
      }
    }
  }

  void _syncActiveTextWithDocument() {
    if (widget.previewOnly) {
      return;
    }
    if (_activeBlockId == null ||
        widget.controller.document.findBlockById(_activeBlockId!) == null) {
      _activeBlockId = _firstEditableBlockId(widget.controller.document.blocks);
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    final block = widget.controller.document.findBlockById(activeId);
    if (block is! MarkflowTextBlock) {
      return;
    }

    final text = serializeInlineNodes(block.inline);
    if (text == _textController.text) {
      _lastTextValue = text;
      return;
    }

    final selection = widget.controller.selection;
    var offset = text.length;
    if (selection != null && selection.focus.blockId == activeId) {
      offset = selection.focus.offset.clamp(0, text.length);
    }

    _isSyncing = true;
    _textController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
    _isSyncing = false;
    _lastTextValue = text;
  }

  @override
  Widget build(BuildContext context) {
    _syncActiveTextWithDocument();
    if (widget.toolbarDock == MarkflowToolbarDock.bubble &&
        !widget.previewOnly &&
        !widget.readOnly) {
      _ensureToolbar();
    } else {
      _removeToolbar();
    }

    final blocks = widget.controller.document.blocks;
    final listView = ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: blocks.length,
      itemBuilder: (context, index) => _buildBlock(
        context,
        blocks[index],
        const _RenderContext(),
      ),
      separatorBuilder: (context, index) =>
          SizedBox(height: widget.theme.blockSpacing),
    );

    if (widget.toolbarDock == MarkflowToolbarDock.top ||
        widget.toolbarDock == MarkflowToolbarDock.bottom) {
      final toolbar = _buildDockedToolbar(context);
      return Column(
        children: widget.toolbarDock == MarkflowToolbarDock.top
            ? [
                toolbar,
                Expanded(child: listView),
              ]
            : [
                Expanded(child: listView),
                toolbar,
              ],
      );
    }

    return listView;
  }

  List<Widget> _buildBlocks(
    BuildContext context,
    List<MarkflowBlock> blocks,
    _RenderContext renderContext,
  ) {
    final widgets = <Widget>[];
    for (final block in blocks) {
      widgets.add(_buildBlock(context, block, renderContext));
    }
    return widgets;
  }

  Widget _buildBlock(
    BuildContext context,
    MarkflowBlock block,
    _RenderContext renderContext,
  ) {
    final custom = widget.theme.blockRenderer?.call(
      context,
      block,
      _toPublicRenderContext(renderContext, block.id == _activeBlockId),
    );
    if (custom != null) {
      return custom;
    }

    if (block is MarkflowParagraphBlock) {
      return _buildTextBlock(context, block, renderContext);
    }
    if (block is MarkflowHeadingBlock) {
      return _buildTextBlock(context, block, renderContext);
    }
    if (block is MarkflowBlockQuoteBlock) {
      final children = _buildBlocks(
        context,
        block.children,
        renderContext.copyWith(blockQuoteDepth: renderContext.blockQuoteDepth + 1),
      );
      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _interleaveSpacing(children, widget.theme.blockSpacing),
      );
      final styled = widget.theme.blockQuoteStyle == null
          ? content
          : DefaultTextStyle.merge(
              style: widget.theme.blockQuoteStyle,
              child: content,
            );
      return Container(
        margin: EdgeInsets.only(left: widget.theme.blockQuoteIndent),
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: widget.theme.blockQuoteBorderColor ??
                  const Color(0xFFB0B0B0),
              width: 3,
            ),
          ),
        ),
        child: styled,
      );
    }
    if (block is MarkflowCalloutBlock) {
      final children = _buildBlocks(
        context,
        block.children,
        renderContext.copyWith(blockQuoteDepth: renderContext.blockQuoteDepth + 1),
      );
      final style = widget.theme.calloutTheme?.styleFor(block.variant);
      final title = block.title ?? _calloutTitle(block.variant);
      final titleStyle = style?.titleStyle ??
          _resolveParagraphStyle(context).copyWith(fontWeight: FontWeight.bold);
      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: titleStyle),
          if (children.isNotEmpty)
            SizedBox(height: widget.theme.blockSpacing / 2),
          ..._interleaveSpacing(children, widget.theme.blockSpacing),
        ],
      );
      return Container(
        margin: EdgeInsets.only(left: widget.theme.blockQuoteIndent),
        padding: style?.padding ?? const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: style?.backgroundColor,
          border: Border(
            left: BorderSide(
              color: style?.borderColor ?? const Color(0xFFB0B0B0),
              width: 3,
            ),
          ),
        ),
        child: content,
      );
    }
    if (block is MarkflowListBlock) {
      return _buildList(context, block, renderContext);
    }
    if (block is MarkflowCodeBlock) {
      return _buildCodeBlock(context, block);
    }
    if (block is MarkflowThematicBreakBlock) {
      return Container(
        height: 1,
        color: widget.theme.thematicBreakColor ?? const Color(0xFFB0B0B0),
        margin: const EdgeInsets.symmetric(vertical: 8),
      );
    }
    if (block is MarkflowCustomBlock) {
      return Text(
        block.markdown,
        style: _resolveParagraphStyle(context),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildList(
    BuildContext context,
    MarkflowListBlock block,
    _RenderContext renderContext,
  ) {
    final custom = widget.theme.blockRenderer?.call(
      context,
      block,
      _toPublicRenderContext(
        renderContext,
        block.id == _activeBlockId,
      ),
    );
    if (custom != null) {
      return custom;
    }
    final children = <Widget>[];
    for (var i = 0; i < block.items.length; i++) {
      final item = block.items[i];
      children.add(
        _buildListItem(
          context,
          block,
          item,
          i,
          renderContext.copyWith(listDepth: renderContext.listDepth + 1),
        ),
      );
      if (!block.tight && i != block.items.length - 1) {
        children.add(SizedBox(height: widget.theme.blockSpacing));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildListItem(
    BuildContext context,
    MarkflowListBlock list,
    MarkflowListItemBlock item,
    int index,
    _RenderContext renderContext,
  ) {
    final custom = widget.theme.blockRenderer?.call(
      context,
      item,
      _toPublicRenderContext(
        renderContext.copyWith(
          list: list,
          listItem: item,
          listIndex: index,
        ),
        item.id == _activeBlockId,
      ),
    );
    if (custom != null) {
      return custom;
    }
    final baseMarker =
        list.ordered ? '${(list.start ?? 1) + index}.' : '-';
    final marker = item.taskState == null
        ? baseMarker
        : '$baseMarker ${item.taskState == MarkflowTaskState.checked ? '[x]' : '[ ]'}';
    final content = _buildBlocks(
      context,
      item.children,
      renderContext.copyWith(listItem: item, list: list, listIndex: index),
    );

    return Padding(
      padding: EdgeInsets.only(left: widget.theme.listIndent * renderContext.listDepth),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Text(
              marker,
              style: _resolveParagraphStyle(context),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _interleaveSpacing(content, widget.theme.blockSpacing),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeBlock(BuildContext context, MarkflowCodeBlock block) {
    final base = _resolveParagraphStyle(context);
    final style = widget.theme.codeStyle ??
        base.copyWith(fontFamily: 'monospace');
    final highlighter = widget.theme.codeHighlighter;
    Widget child;
    if (highlighter != null) {
      final span = highlighter(block.code, block.info, style);
      child = RichText(
        text: TextSpan(style: style, children: [span]),
      );
    } else {
      child = Text(block.code, style: style);
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      color: widget.theme.codeBackgroundColor ?? const Color(0xFFF0F0F0),
      child: child,
    );
  }

  Widget _buildTextBlock(
    BuildContext context,
    MarkflowTextBlock block,
    _RenderContext renderContext,
  ) {
    final isActive = !widget.previewOnly && block.id == _activeBlockId;
    final style = _resolveTextStyle(context, block);
    Widget content;
    if (isActive) {
      content = _buildEditableTextBlock(context, block, style, renderContext);
    } else {
      content = GestureDetector(
        onTap: widget.previewOnly ? null : () => _activateBlock(block.id),
        child: RichText(
          text: TextSpan(
            style: style,
            children: _inlineToSpans(context, block.inline, style),
          ),
        ),
      );
    }

    if (isActive) {
      return MouseRegion(
        onEnter: (_) => _setHoveringActive(true),
        onExit: (_) => _setHoveringActive(false),
        child: CompositedTransformTarget(
          link: _toolbarLink,
          child: content,
        ),
      );
    }
    return content;
  }

  Widget _buildEditableTextBlock(
    BuildContext context,
    MarkflowTextBlock block,
    TextStyle style,
    _RenderContext renderContext,
  ) {
    final formatters = <TextInputFormatter>[];
    if (!widget.readOnly) {
      if (widget.enableSmartPaste) {
        formatters.add(const _SmartPasteFormatter());
      }
      if (widget.enableAutoPair) {
        formatters.add(const _AutoPairFormatter());
      }
    }
    return Shortcuts(
      shortcuts: _shortcutMap(),
      child: Actions(
        actions: _actionMap(),
        child: TextField(
          controller: _textController,
          focusNode: _focusNode,
          minLines: 1,
          maxLines: null,
          style: style,
          readOnly: widget.readOnly,
          enableInteractiveSelection: true,
          inputFormatters: formatters,
          decoration: const InputDecoration(
            isDense: true,
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ),
    );
  }

  void _activateBlock(MarkflowBlockId id) {
    if (widget.previewOnly) {
      return;
    }
    if (_activeBlockId == id) {
      return;
    }
    setState(() {
      _activeBlockId = id;
      _syncActiveTextWithDocument();
      _focusNode.requestFocus();
      _markToolbarNeedsBuild();
      _clearMentionResults();
    });
  }

  void _handleEnter(MarkflowTextBlock block, _RenderContext renderContext) {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final selection = _textController.selection;
    if (!selection.isValid || !selection.isCollapsed) {
      return;
    }
    final offset = selection.baseOffset;

    if (renderContext.listItem != null) {
      if (block.plainText.isEmpty) {
        widget.controller.applyCommand(
          ExitListItemCommand(listItemId: renderContext.listItem!.id),
        );
        _activateSelectionBlock();
        return;
      }
      widget.controller.applyCommand(
        SplitListItemCommand(
          listItemId: renderContext.listItem!.id,
          blockId: block.id,
          offset: offset,
        ),
      );
      _activateSelectionBlock();
      return;
    }

    widget.controller.applyCommand(
      SplitTextBlockCommand(blockId: block.id, offset: offset),
    );
    _activateSelectionBlock();
  }

  bool _handleBackspace(MarkflowTextBlock block, _RenderContext renderContext) {
    if (widget.readOnly || widget.previewOnly) {
      return false;
    }
    final selection = _textController.selection;
    if (!selection.isValid || !selection.isCollapsed) {
      return false;
    }
    if (selection.baseOffset > 0) {
      return false;
    }

    if (renderContext.listItem != null) {
      final listItem = renderContext.listItem!;
      final list = renderContext.list;
      if (list != null && renderContext.listIndex > 0) {
        final previousItem = list.items[renderContext.listIndex - 1];
        widget.controller.applyCommand(
          MergeListItemsCommand(
            firstItemId: previousItem.id,
            secondItemId: listItem.id,
          ),
        );
        _activateSelectionBlock();
        return true;
      }

      widget.controller.applyCommand(
        ExitListItemCommand(listItemId: listItem.id),
      );
      _activateSelectionBlock();
      return true;
    }

    final previousId =
        widget.controller.document.previousTextBlockId(block.id);
    if (previousId == null) {
      return false;
    }
    widget.controller.applyCommand(
      MergeTextBlocksCommand(
        firstBlockId: previousId,
        secondBlockId: block.id,
      ),
    );
    _activateSelectionBlock();
    return true;
  }

  bool _handleArrowNavigation(
    MarkflowTextBlock block,
    LogicalKeyboardKey key,
    bool extendSelection,
  ) {
    if (key != LogicalKeyboardKey.arrowUp &&
        key != LogicalKeyboardKey.arrowDown &&
        key != LogicalKeyboardKey.arrowLeft &&
        key != LogicalKeyboardKey.arrowRight) {
      return false;
    }
    final selection = _textController.selection;
    if (!selection.isValid) {
      return false;
    }
    final caret = selection.extentOffset;
    final textLength = block.plainText.length;

    if (key == LogicalKeyboardKey.arrowUp && caret == 0) {
      final previousId =
          widget.controller.document.previousTextBlockId(block.id);
      if (previousId == null) {
        return false;
      }
      final previousBlock =
          widget.controller.document.findBlockById(previousId);
      final previousOffset =
          previousBlock is MarkflowTextBlock ? previousBlock.plainText.length : 0;
      _moveCaretToBlock(
        previousId,
        offset: previousOffset,
        extend: extendSelection,
        currentBlock: block,
        currentOffset: caret,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.arrowDown && caret == textLength) {
      final nextId = widget.controller.document.nextTextBlockId(block.id);
      if (nextId == null) {
        return false;
      }
      _moveCaretToBlock(
        nextId,
        offset: 0,
        extend: extendSelection,
        currentBlock: block,
        currentOffset: caret,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.arrowLeft && caret == 0) {
      final previousId =
          widget.controller.document.previousTextBlockId(block.id);
      if (previousId == null) {
        return false;
      }
      final previousBlock =
          widget.controller.document.findBlockById(previousId);
      final previousOffset =
          previousBlock is MarkflowTextBlock ? previousBlock.plainText.length : 0;
      _moveCaretToBlock(
        previousId,
        offset: previousOffset,
        extend: extendSelection,
        currentBlock: block,
        currentOffset: caret,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight && caret == textLength) {
      final nextId = widget.controller.document.nextTextBlockId(block.id);
      if (nextId == null) {
        return false;
      }
      _moveCaretToBlock(
        nextId,
        offset: 0,
        extend: extendSelection,
        currentBlock: block,
        currentOffset: caret,
      );
      return true;
    }
    return false;
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return false;
    }
    if (!_focusNode.hasFocus) {
      return false;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return false;
    }
    final block = widget.controller.document.findBlockById(activeId);
    if (block is! MarkflowTextBlock) {
      return false;
    }

    final key = event.logicalKey;
    final extendSelection = HardwareKeyboard.instance.isShiftPressed;
    if (_handleArrowNavigation(block, key, extendSelection)) {
      return true;
    }

    if (widget.previewOnly) {
      return false;
    }

    if (widget.readOnly) {
      return false;
    }

    final renderContext = _renderContextForBlock(block);
    if (widget.enableListIndent && renderContext.listItem != null) {
      if (key == LogicalKeyboardKey.tab && !extendSelection) {
        _indentListItem(renderContext.listItem!.id);
        return true;
      }
      if (key == LogicalKeyboardKey.tab && extendSelection) {
        _outdentListItem(renderContext.listItem!.id);
        return true;
      }
    }
    if (key == LogicalKeyboardKey.enter) {
      _handleEnter(block, renderContext);
      return true;
    }
    if (key == LogicalKeyboardKey.backspace) {
      final handled = _handleBackspace(block, renderContext);
      if (handled) {
        return true;
      }
    }
    return false;
  }

  _RenderContext _renderContextForBlock(MarkflowTextBlock block) {
    final listItem =
        widget.controller.document.findListItemContainingBlock(block.id);
    if (listItem == null) {
      return const _RenderContext();
    }
    final location =
        widget.controller.document.findListItemLocation(listItem.id);
    return _RenderContext(
      list: location?.list,
      listItem: listItem,
      listIndex: location?.listIndex ?? 0,
    );
  }

  void _moveCaretToBlock(
    MarkflowBlockId targetId, {
    required int offset,
    required bool extend,
    required MarkflowTextBlock currentBlock,
    required int currentOffset,
  }) {
    final focus = MarkflowPosition(blockId: targetId, offset: offset);
    if (extend) {
      final anchor = widget.controller.selection?.anchor ??
          MarkflowPosition(blockId: currentBlock.id, offset: currentOffset);
      widget.controller.setSelectionRange(anchor, focus);
    } else {
      widget.controller.setSelectionRange(focus, focus);
    }
    setState(() {
      _activeBlockId = targetId;
      _syncActiveTextWithDocument();
      _focusNode.requestFocus();
      _markToolbarNeedsBuild();
    });
  }

  void _activateSelectionBlock() {
    final selection = widget.controller.selection;
    if (selection == null) {
      return;
    }
    _activeBlockId = selection.focus.blockId;
    _syncActiveTextWithDocument();
    _focusNode.requestFocus();
    _markToolbarNeedsBuild();
  }

  TextStyle _resolveParagraphStyle(BuildContext context) {
    return widget.theme.paragraphStyle ??
        DefaultTextStyle.of(context).style;
  }

  TextStyle _resolveTextStyle(BuildContext context, MarkflowTextBlock block) {
    final base = _resolveParagraphStyle(context);
    if (block is MarkflowHeadingBlock) {
      return widget.theme.headingStyle ??
          base.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: (base.fontSize ?? 14) * 1.4,
          );
    }
    return base;
  }

  List<InlineSpan> _inlineToSpans(
    BuildContext context,
    List<MarkflowInlineNode> nodes,
    TextStyle base,
  ) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      spans.addAll(_inlineNodeToSpan(context, node, base));
    }
    return spans;
  }

  List<InlineSpan> _inlineNodeToSpan(
    BuildContext context,
    MarkflowInlineNode node,
    TextStyle base,
  ) {
    final custom = widget.theme.inlineRenderer?.call(context, node, base);
    if (custom != null) {
      return [custom];
    }
    if (node is MarkflowInlineText) {
      return [TextSpan(text: node.text, style: base)];
    }
    if (node is MarkflowInlineEmphasis) {
      final style = widget.theme.emphasisStyle ??
          base.copyWith(fontStyle: FontStyle.italic);
      return [
        TextSpan(
          style: style,
          children: _inlineToSpans(context, node.children, style),
        ),
      ];
    }
    if (node is MarkflowInlineStrong) {
      final style = widget.theme.strongStyle ??
          base.copyWith(fontWeight: FontWeight.bold);
      return [
        TextSpan(
          style: style,
          children: _inlineToSpans(context, node.children, style),
        ),
      ];
    }
    if (node is MarkflowInlineStrikethrough) {
      final style = widget.theme.strikethroughStyle ??
          base.copyWith(decoration: TextDecoration.lineThrough);
      return [
        TextSpan(
          style: style,
          children: _inlineToSpans(context, node.children, style),
        ),
      ];
    }
    if (node is MarkflowInlineCode) {
      final style = widget.theme.codeStyle ??
          base.copyWith(fontFamily: 'monospace');
      return [TextSpan(text: node.code, style: style)];
    }
    if (node is MarkflowInlineLink) {
      final style = widget.theme.linkStyle ??
          base.copyWith(
            color: const Color(0xFF0066CC),
            decoration: TextDecoration.underline,
          );
      final recognizer = widget.onLinkTap == null
          ? null
          : (TapGestureRecognizer()
            ..onTap = () {
              widget.onLinkTap?.call(node.destination, node.title);
            });
      return [
        TextSpan(
          style: style,
          text: _inlineText(node.children),
          recognizer: recognizer,
        ),
      ];
    }
    if (node is MarkflowInlineImage) {
      final imageBuilder = widget.theme.imageBuilder;
      if (imageBuilder != null) {
        return [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            baseline: TextBaseline.alphabetic,
            child: imageBuilder(context, node),
          ),
        ];
      }
      return [TextSpan(text: node.altText, style: base)];
    }
    if (node is MarkflowInlineHardBreak) {
      return [TextSpan(text: '\n', style: base)];
    }
    if (node is MarkflowInlineSoftBreak) {
      return [TextSpan(text: '\n', style: base)];
    }
    return [];
  }

  String _inlineText(List<MarkflowInlineNode> nodes) {
    return nodes.map((node) => node.toPlainText()).join();
  }

  String _calloutTitle(MarkflowCalloutVariant variant) {
    switch (variant) {
      case MarkflowCalloutVariant.info:
        return 'Info';
      case MarkflowCalloutVariant.warning:
        return 'Warning';
      case MarkflowCalloutVariant.tip:
        return 'Tip';
      case MarkflowCalloutVariant.note:
        return 'Note';
    }
  }

  void _maybeNotifyMention(
    String text,
    TextSelection selection,
    MarkflowPosition anchor,
    MarkflowPosition focus,
  ) {
    final handler = widget.onMentionTrigger;
    if (!selection.isCollapsed) {
      _clearMentionResults();
      return;
    }
    final caret = selection.baseOffset;
    if (caret < 0 || caret > text.length) {
      _clearMentionResults();
      return;
    }
    final match = _findMentionMatch(text, caret);
    if (match == null) {
      _clearMentionResults();
      return;
    }
    final request = MarkflowMentionRequest(
      blockId: anchor.blockId,
      trigger: match.trigger,
      query: match.query,
      triggerOffset: match.triggerOffset,
      queryStart: match.queryStart,
      queryEnd: match.queryEnd,
      selection: MarkflowSelection(anchor: anchor, focus: focus),
      text: text,
    );
    handler?.call(request);
    _updateMentionOverlay(request);
  }

  _MentionMatch? _findMentionMatch(String text, int caret) {
    if (widget.mentionTriggers.isEmpty) {
      return null;
    }
    for (var index = caret - 1; index >= 0; index--) {
      final char = text[index];
      if (_isWhitespace(char)) {
        return null;
      }
      if (widget.mentionTriggers.contains(char)) {
        if (index > 0 && !_isWhitespace(text[index - 1])) {
          return null;
        }
        final query = text.substring(index + 1, caret);
        return _MentionMatch(
          trigger: char,
          query: query,
          triggerOffset: index,
          queryStart: index + 1,
          queryEnd: caret,
        );
      }
    }
    return null;
  }

  bool _isWhitespace(String char) {
    return char.trim().isEmpty;
  }

  List<Widget> _interleaveSpacing(List<Widget> widgets, double spacing) {
    if (widgets.length <= 1) {
      return widgets;
    }
    final spaced = <Widget>[];
    for (var i = 0; i < widgets.length; i++) {
      spaced.add(widgets[i]);
      if (i != widgets.length - 1) {
        spaced.add(SizedBox(height: spacing));
      }
    }
    return spaced;
  }

  MarkflowBlockId? _firstEditableBlockId(List<MarkflowBlock> blocks) {
    for (final block in blocks) {
      if (block is MarkflowTextBlock) {
        return block.id;
      }
      if (block is MarkflowBlockQuoteBlock) {
        final nested = _firstEditableBlockId(block.children);
        if (nested != null) {
          return nested;
        }
      } else if (block is MarkflowCalloutBlock) {
        final nested = _firstEditableBlockId(block.children);
        if (nested != null) {
          return nested;
        }
      } else if (block is MarkflowListBlock) {
        for (final item in block.items) {
          final nested = _firstEditableBlockId(item.children);
          if (nested != null) {
            return nested;
          }
        }
      } else if (block is MarkflowListItemBlock) {
        final nested = _firstEditableBlockId(block.children);
        if (nested != null) {
          return nested;
        }
      }
    }
    return null;
  }

  MarkflowRenderContext _toPublicRenderContext(
    _RenderContext context,
    bool isActive,
  ) {
    return MarkflowRenderContext(
      isActive: isActive,
      listDepth: context.listDepth,
      blockQuoteDepth: context.blockQuoteDepth,
      list: context.list,
      listItem: context.listItem,
      listIndex: context.listIndex,
    );
  }

  void _ensureToolbar() {
    if (widget.toolbarDock != MarkflowToolbarDock.bubble ||
        widget.readOnly ||
        widget.previewOnly) {
      return;
    }
    if (_toolbarEntry != null) {
      return;
    }
    final overlay = Overlay.of(context);
    if (overlay == null) {
      return;
    }
    _toolbarEntry = OverlayEntry(builder: _buildToolbarOverlay);
    overlay.insert(_toolbarEntry!);
  }

  void _removeToolbar() {
    _toolbarEntry?.remove();
    _toolbarEntry = null;
  }

  void _markToolbarNeedsBuild() {
    _toolbarEntry?.markNeedsBuild();
  }

  Widget _buildToolbarOverlay(BuildContext context) {
    if (!_shouldShowToolbar()) {
      return const SizedBox.shrink();
    }

    return CompositedTransformFollower(
      link: _toolbarLink,
      showWhenUnlinked: false,
      offset: widget.toolbarOffset,
      child: Material(
        color: Colors.transparent,
        child: _buildToolbar(context),
      ),
    );
  }

  Widget _buildDockedToolbar(BuildContext context) {
    if (!_shouldShowToolbar()) {
      return const SizedBox.shrink();
    }
    return Material(
      color: Colors.transparent,
      child: _buildToolbar(context),
    );
  }

  Future<void> _updateMentionOverlay(MarkflowMentionRequest request) async {
    final builder = widget.mentionSuggestions;
    if (builder == null || widget.readOnly || widget.previewOnly) {
      return;
    }
    final token = ++_mentionRequestToken;
    final result = await Future.value(builder(request));
    if (!mounted || token != _mentionRequestToken) {
      return;
    }
    _mentionRequest = request;
    _mentionResults = result;
    if (result.isEmpty) {
      _removeMentionOverlay();
    } else {
      _ensureMentionOverlay();
      _mentionEntry?.markNeedsBuild();
    }
  }

  void _ensureMentionOverlay() {
    if (_mentionEntry != null) {
      return;
    }
    final overlay = Overlay.of(context);
    if (overlay == null) {
      return;
    }
    _mentionEntry = OverlayEntry(builder: _buildMentionOverlay);
    overlay.insert(_mentionEntry!);
  }

  void _removeMentionOverlay() {
    _mentionEntry?.remove();
    _mentionEntry = null;
  }

  void _clearMentionResults() {
    _mentionRequest = null;
    _mentionResults = const [];
    _removeMentionOverlay();
  }

  Widget _buildMentionOverlay(BuildContext context) {
    if (widget.readOnly || widget.previewOnly) {
      return const SizedBox.shrink();
    }
    if (_mentionResults.isEmpty || _mentionRequest == null) {
      return const SizedBox.shrink();
    }
    if (_activeBlockId == null || !_focusNode.hasFocus) {
      return const SizedBox.shrink();
    }
    final items = _mentionResults;
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    return CompositedTransformFollower(
      link: _toolbarLink,
      showWhenUnlinked: false,
      offset: widget.mentionOverlayOffset,
      child: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220, minWidth: 180),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            shrinkWrap: true,
            children: items.map((suggestion) {
              final child = widget.mentionItemBuilder?.call(
                    context,
                    suggestion,
                  ) ??
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(suggestion.label),
                        if (suggestion.subtitle != null)
                          Text(
                            suggestion.subtitle!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  );
              return MouseRegion(
                onEnter: (_) => widget.onMentionHover?.call(suggestion),
                child: InkWell(
                  onTap: () => _applyMentionSuggestion(suggestion),
                  child: child,
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final actions = _toolbarActions();
    return widget.toolbarBuilder?.call(context, actions) ??
        MarkflowToolbar(
          actions: actions,
          theme: widget.theme,
        );
  }

  bool _shouldShowToolbar() {
    if (widget.readOnly || widget.previewOnly) {
      return false;
    }
    if (_activeBlockId == null) {
      return false;
    }
    switch (widget.toolbarVisibility) {
      case MarkflowToolbarVisibility.always:
        return true;
      case MarkflowToolbarVisibility.selection:
        if (!_focusNode.hasFocus) {
          return false;
        }
        final selection = _textController.selection;
        return selection.isValid && !selection.isCollapsed;
      case MarkflowToolbarVisibility.hover:
        return _isHoveringActiveBlock;
    }
  }

  void _setHoveringActive(bool value) {
    if (_isHoveringActiveBlock == value) {
      return;
    }
    setState(() {
      _isHoveringActiveBlock = value;
      _markToolbarNeedsBuild();
    });
  }

  MarkflowToolbarActions _toolbarActions() {
    return MarkflowToolbarActions(
      onBold: () => _applyInlineWrap('**', '**'),
      onItalic: () => _applyInlineWrap('*', '*'),
      onStrikethrough: () => _applyInlineWrap('~~', '~~'),
      onCode: () => _applyInlineWrap('`', '`'),
      onLink: _applyLink,
      onImage: _requestImageInsert,
      onBlockQuote: _toggleBlockQuote,
      onCodeBlock: _toggleCodeBlock,
      onHorizontalRule: _insertHorizontalRule,
      onUnorderedList: () => _toggleList(ordered: false),
      onOrderedList: () => _toggleList(ordered: true),
      onTaskList: () =>
          _toggleList(ordered: false, taskState: MarkflowTaskState.unchecked),
      onHeading1: () => _applyHeading(1),
      onHeading2: () => _applyHeading(2),
      onParagraph: _applyParagraph,
    );
  }

  void _applyHeading(int level) {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final selection = widget.controller.selection;
    final document = widget.controller.document;
    final ids = _selectedTopLevelBlockIds(selection, document);
    if (ids.isNotEmpty) {
      for (final id in ids) {
        widget.controller.applyCommand(
          ConvertBlockCommand(
            blockId: id,
            kind: MarkflowBlockKind.heading,
            headingLevel: level,
          ),
        );
      }
      _activateSelectionBlock();
      return;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    widget.controller.convertBlockToHeading(activeId, level);
  }

  void _applyParagraph() {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final selection = widget.controller.selection;
    final document = widget.controller.document;
    final ids = _selectedTopLevelBlockIds(selection, document);
    if (ids.isNotEmpty) {
      for (final id in ids) {
        widget.controller.applyCommand(
          ConvertBlockCommand(
            blockId: id,
            kind: MarkflowBlockKind.paragraph,
          ),
        );
      }
      _activateSelectionBlock();
      return;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    widget.controller.convertBlockToParagraph(activeId);
  }

  void _applyInlineWrap(String prefix, String suffix) {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final selection = _textController.selection;
    if (!selection.isValid) {
      return;
    }
    final text = _textController.text;
    final start = selection.start;
    final end = selection.end;
    if (start < 0 || end < 0) {
      return;
    }

    final before = text.substring(0, start);
    final middle = text.substring(start, end);
    final after = text.substring(end);
    final wrapped = '$before$prefix$middle$suffix$after';

    TextSelection newSelection;
    if (selection.isCollapsed) {
      newSelection = TextSelection.collapsed(offset: start + prefix.length);
    } else {
      newSelection = TextSelection(
        baseOffset: start + prefix.length,
        extentOffset: end + prefix.length,
      );
    }

    _textController.value = TextEditingValue(
      text: wrapped,
      selection: newSelection,
    );
  }

  void _applyMentionSuggestion(MarkflowMentionSuggestion suggestion) {
    final request = _mentionRequest;
    if (request == null) {
      return;
    }
    final insertText = suggestion.insertText.isEmpty
        ? '${request.trigger}${suggestion.label}'
        : suggestion.insertText;
    _replaceTextRange(request.triggerOffset, request.queryEnd, insertText);
    widget.onMentionTap?.call(suggestion);
    _clearMentionResults();
  }

  void _insertMarkdownAtSelection(String markdown) {
    final selection = _textController.selection;
    if (!selection.isValid) {
      return;
    }
    _replaceTextRange(selection.start, selection.end, markdown);
  }

  void _replaceTextRange(int start, int end, String replacement) {
    final text = _textController.text;
    if (start < 0 || end < start || end > text.length) {
      return;
    }
    final updated = text.replaceRange(start, end, replacement);
    _textController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + replacement.length),
    );
  }

  void _applyLink() {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final selection = _textController.selection;
    if (!selection.isValid) {
      return;
    }
    final text = _textController.text;
    final start = selection.start;
    final end = selection.end;
    if (start < 0 || end < 0) {
      return;
    }
    final urlPlaceholder = 'https://';
    final selectedText =
        selection.isCollapsed ? '' : text.substring(start, end);
    final replacement = selection.isCollapsed
        ? '[]($urlPlaceholder)'
        : '[$selectedText]($urlPlaceholder)';
    final before = text.substring(0, start);
    final after = text.substring(end);
    final updated = '$before$replacement$after';

    final urlIndex = replacement.indexOf(urlPlaceholder);
    final newSelection = selection.isCollapsed
        ? TextSelection.collapsed(offset: before.length + 1)
        : TextSelection.collapsed(
            offset: before.length + urlIndex + urlPlaceholder.length,
          );

    _textController.value = TextEditingValue(
      text: updated,
      selection: newSelection,
    );
  }

  Future<void> _requestImageInsert() async {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final callback = widget.onImageInsert;
    if (callback == null) {
      return;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    final selection = _textController.selection;
    if (!selection.isValid) {
      return;
    }
    final payload = await callback(
      MarkflowImageInsertRequest(
        blockId: activeId,
        selection: selection,
        text: _textController.text,
      ),
    );
    if (payload == null) {
      return;
    }
    final markdown = _buildImageMarkdown(payload, selection);
    _insertMarkdownAtSelection(markdown);
  }

  String _buildImageMarkdown(
    MarkflowImagePayload payload,
    TextSelection selection,
  ) {
    final alt = payload.altText.isNotEmpty
        ? payload.altText
        : selection.isValid && !selection.isCollapsed
            ? _textController.text
                .substring(selection.start, selection.end)
            : 'image';
    final title = payload.title;
    final titlePart = title == null || title.isEmpty
        ? ''
        : ' "${title.replaceAll('"', '\\"')}"';
    return '![${alt}](${payload.destination}$titlePart)';
  }

  void _toggleBlockQuote() {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final selection = widget.controller.selection;
    final document = widget.controller.document;
    final selectionIds = _selectedTopLevelBlockIds(selection, document);
    if (selectionIds.isNotEmpty) {
      widget.controller.applyCommand(
        WrapTopLevelBlocksInBlockQuoteCommand(blockIds: selectionIds),
      );
      _activateSelectionBlock();
      return;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    widget.controller.applyCommand(
      ToggleBlockQuoteCommand(blockId: activeId),
    );
  }

  void _toggleCodeBlock() {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    widget.controller.applyCommand(
      ToggleCodeBlockCommand(blockId: activeId),
    );
  }

  void _insertHorizontalRule() {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    widget.controller.applyCommand(
      InsertThematicBreakCommand(afterBlockId: activeId),
    );
  }

  void _toggleList({
    required bool ordered,
    MarkflowTaskState? taskState,
  }) {
    if (widget.readOnly || widget.previewOnly) {
      return;
    }
    final selection = widget.controller.selection;
    final document = widget.controller.document;

    final selectionIds = _selectedTopLevelBlockIds(selection, document);
    if (selectionIds.isNotEmpty) {
      widget.controller.applyCommand(
        ConvertTopLevelBlocksToListCommand(
          blockIds: selectionIds,
          ordered: ordered,
          taskState: taskState,
        ),
      );
      _activateSelectionBlock();
      return;
    }

    final activeId = _activeBlockId;
    if (activeId == null) {
      return;
    }
    final listItem = document.findListItemContainingBlock(activeId);
    if (listItem == null) {
      final index = document.indexOfBlockId(activeId);
      if (index != -1) {
        widget.controller.applyCommand(
          ConvertTopLevelBlocksToListCommand(
            blockIds: [activeId],
            ordered: ordered,
            taskState: taskState,
          ),
        );
        _activateSelectionBlock();
      }
      return;
    }

    final list = document.listByItemId(listItem.id);
    if (list == null) {
      return;
    }
    if (taskState != null) {
      final alreadyTask =
          list.items.every((item) => item.taskState != null);
      if (alreadyTask) {
        widget.controller.applyCommand(
          UpdateListKindCommand(
            listId: list.id,
            ordered: list.ordered,
            taskState: null,
          ),
        );
      } else {
        widget.controller.applyCommand(
          UpdateListKindCommand(
            listId: list.id,
            ordered: false,
            taskState: taskState,
          ),
        );
      }
      return;
    }

    final isSameKind =
        list.ordered == ordered && list.items.every((item) => item.taskState == null);
    if (isSameKind) {
      widget.controller.applyCommand(UnwrapListCommand(listId: list.id));
      _activateSelectionBlock();
      return;
    }
    widget.controller.applyCommand(
      UpdateListKindCommand(
        listId: list.id,
        ordered: ordered,
        taskState: null,
      ),
    );
  }

  void _indentListItem(MarkflowBlockId listItemId) {
    widget.controller.applyCommand(
      IndentListItemCommand(listItemId: listItemId),
    );
    _activateSelectionBlock();
  }

  void _outdentListItem(MarkflowBlockId listItemId) {
    widget.controller.applyCommand(
      OutdentListItemCommand(listItemId: listItemId),
    );
    _activateSelectionBlock();
  }

  List<MarkflowBlockId> _selectedTopLevelBlockIds(
    MarkflowSelection? selection,
    MarkflowDocument document,
  ) {
    if (selection == null) {
      return const [];
    }
    if (selection.isCollapsed) {
      return const [];
    }
    final startIndex = document.indexOfBlockId(selection.anchor.blockId);
    final endIndex = document.indexOfBlockId(selection.focus.blockId);
    if (startIndex == -1 || endIndex == -1) {
      return const [];
    }
    final start = startIndex < endIndex ? startIndex : endIndex;
    final end = startIndex < endIndex ? endIndex : startIndex;
    final ids = <MarkflowBlockId>[];
    for (var i = start; i <= end; i++) {
      ids.add(document.blocks[i].id);
    }
    return ids;
  }

  Map<ShortcutActivator, Intent> _shortcutMap() {
    return <ShortcutActivator, Intent>{
      const SingleActivator(LogicalKeyboardKey.keyB, control: true):
          const _BoldIntent(),
      const SingleActivator(LogicalKeyboardKey.keyB, meta: true):
          const _BoldIntent(),
      const SingleActivator(LogicalKeyboardKey.keyI, control: true):
          const _ItalicIntent(),
      const SingleActivator(LogicalKeyboardKey.keyI, meta: true):
          const _ItalicIntent(),
      const SingleActivator(LogicalKeyboardKey.keyE, control: true):
          const _CodeIntent(),
      const SingleActivator(LogicalKeyboardKey.keyE, meta: true):
          const _CodeIntent(),
      const SingleActivator(LogicalKeyboardKey.keyX, control: true, shift: true):
          const _StrikethroughIntent(),
      const SingleActivator(LogicalKeyboardKey.keyX, meta: true, shift: true):
          const _StrikethroughIntent(),
      const SingleActivator(LogicalKeyboardKey.keyK, control: true):
          const _LinkIntent(),
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
          const _LinkIntent(),
      const SingleActivator(LogicalKeyboardKey.keyQ, control: true, shift: true):
          const _BlockQuoteIntent(),
      const SingleActivator(LogicalKeyboardKey.keyQ, meta: true, shift: true):
          const _BlockQuoteIntent(),
      const SingleActivator(LogicalKeyboardKey.keyC, control: true, shift: true):
          const _CodeBlockIntent(),
      const SingleActivator(LogicalKeyboardKey.keyC, meta: true, shift: true):
          const _CodeBlockIntent(),
      const SingleActivator(LogicalKeyboardKey.keyH, control: true, shift: true):
          const _HorizontalRuleIntent(),
      const SingleActivator(LogicalKeyboardKey.keyH, meta: true, shift: true):
          const _HorizontalRuleIntent(),
      const SingleActivator(LogicalKeyboardKey.digit7, control: true, shift: true):
          const _OrderedListIntent(),
      const SingleActivator(LogicalKeyboardKey.digit7, meta: true, shift: true):
          const _OrderedListIntent(),
      const SingleActivator(LogicalKeyboardKey.digit8, control: true, shift: true):
          const _UnorderedListIntent(),
      const SingleActivator(LogicalKeyboardKey.digit8, meta: true, shift: true):
          const _UnorderedListIntent(),
      const SingleActivator(LogicalKeyboardKey.keyT, control: true, shift: true):
          const _TaskListIntent(),
      const SingleActivator(LogicalKeyboardKey.keyT, meta: true, shift: true):
          const _TaskListIntent(),
      const SingleActivator(LogicalKeyboardKey.digit1, control: true):
          const _HeadingIntent(1),
      const SingleActivator(LogicalKeyboardKey.digit1, meta: true):
          const _HeadingIntent(1),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true):
          const _HeadingIntent(2),
      const SingleActivator(LogicalKeyboardKey.digit2, meta: true):
          const _HeadingIntent(2),
      const SingleActivator(LogicalKeyboardKey.digit0, control: true):
          const _ParagraphIntent(),
      const SingleActivator(LogicalKeyboardKey.digit0, meta: true):
          const _ParagraphIntent(),
    };
  }

  Map<Type, Action<Intent>> _actionMap() {
    return <Type, Action<Intent>>{
      _BoldIntent: CallbackAction<_BoldIntent>(
        onInvoke: (intent) {
          _applyInlineWrap('**', '**');
          return null;
        },
      ),
      _ItalicIntent: CallbackAction<_ItalicIntent>(
        onInvoke: (intent) {
          _applyInlineWrap('*', '*');
          return null;
        },
      ),
      _CodeIntent: CallbackAction<_CodeIntent>(
        onInvoke: (intent) {
          _applyInlineWrap('`', '`');
          return null;
        },
      ),
      _StrikethroughIntent: CallbackAction<_StrikethroughIntent>(
        onInvoke: (intent) {
          _applyInlineWrap('~~', '~~');
          return null;
        },
      ),
      _LinkIntent: CallbackAction<_LinkIntent>(
        onInvoke: (intent) {
          _applyLink();
          return null;
        },
      ),
      _BlockQuoteIntent: CallbackAction<_BlockQuoteIntent>(
        onInvoke: (intent) {
          _toggleBlockQuote();
          return null;
        },
      ),
      _CodeBlockIntent: CallbackAction<_CodeBlockIntent>(
        onInvoke: (intent) {
          _toggleCodeBlock();
          return null;
        },
      ),
      _HorizontalRuleIntent: CallbackAction<_HorizontalRuleIntent>(
        onInvoke: (intent) {
          _insertHorizontalRule();
          return null;
        },
      ),
      _UnorderedListIntent: CallbackAction<_UnorderedListIntent>(
        onInvoke: (intent) {
          _toggleList(ordered: false);
          return null;
        },
      ),
      _OrderedListIntent: CallbackAction<_OrderedListIntent>(
        onInvoke: (intent) {
          _toggleList(ordered: true);
          return null;
        },
      ),
      _TaskListIntent: CallbackAction<_TaskListIntent>(
        onInvoke: (intent) {
          _toggleList(
            ordered: false,
            taskState: MarkflowTaskState.unchecked,
          );
          return null;
        },
      ),
      _HeadingIntent: CallbackAction<_HeadingIntent>(
        onInvoke: (intent) {
          _applyHeading(intent.level);
          return null;
        },
      ),
      _ParagraphIntent: CallbackAction<_ParagraphIntent>(
        onInvoke: (intent) {
          _applyParagraph();
          return null;
        },
      ),
    };
  }
}

/// Context for an in-progress mention query.
///
/// Contains the trigger, query range, and selection so you can compute
/// suggestion lists or apply custom filtering.
class MarkflowMentionRequest {
  const MarkflowMentionRequest({
    required this.blockId,
    required this.trigger,
    required this.query,
    required this.triggerOffset,
    required this.queryStart,
    required this.queryEnd,
    required this.selection,
    required this.text,
  });

  final MarkflowBlockId blockId;
  final String trigger;
  final String query;
  final int triggerOffset;
  final int queryStart;
  final int queryEnd;
  final MarkflowSelection selection;
  final String text;
}

/// A mention candidate shown in the overlay list.
///
/// Use [insertText] to control what gets inserted into the document. When empty,
/// the editor inserts `trigger + label`.
class MarkflowMentionSuggestion {
  const MarkflowMentionSuggestion({
    required this.id,
    required this.label,
    this.insertText = '',
    this.subtitle,
  });

  final String id;
  final String label;
  final String insertText;
  final String? subtitle;
}

/// Builder for rendering a mention suggestion row.
typedef MarkflowMentionItemBuilder = Widget Function(
  BuildContext context,
  MarkflowMentionSuggestion suggestion,
);

/// Result returned by [MarkflowEditor.onImageInsert].
///
/// Converts into Markdown image syntax in the active paragraph.
class MarkflowImagePayload {
  const MarkflowImagePayload({
    required this.destination,
    this.altText = '',
    this.title,
  });

  final String destination;
  final String altText;
  final String? title;
}

/// Payload passed to [MarkflowEditor.onImageInsert].
///
/// Use it to build file pickers or image upload flows.
class MarkflowImageInsertRequest {
  const MarkflowImageInsertRequest({
    required this.blockId,
    required this.selection,
    required this.text,
  });

  final MarkflowBlockId blockId;
  final TextSelection selection;
  final String text;
}

class _MentionMatch {
  const _MentionMatch({
    required this.trigger,
    required this.query,
    required this.triggerOffset,
    required this.queryStart,
    required this.queryEnd,
  });

  final String trigger;
  final String query;
  final int triggerOffset;
  final int queryStart;
  final int queryEnd;
}

class _BoldIntent extends Intent {
  const _BoldIntent();
}

class _ItalicIntent extends Intent {
  const _ItalicIntent();
}

class _CodeIntent extends Intent {
  const _CodeIntent();
}

class _StrikethroughIntent extends Intent {
  const _StrikethroughIntent();
}

class _LinkIntent extends Intent {
  const _LinkIntent();
}

class _BlockQuoteIntent extends Intent {
  const _BlockQuoteIntent();
}

class _CodeBlockIntent extends Intent {
  const _CodeBlockIntent();
}

class _HorizontalRuleIntent extends Intent {
  const _HorizontalRuleIntent();
}

class _UnorderedListIntent extends Intent {
  const _UnorderedListIntent();
}

class _OrderedListIntent extends Intent {
  const _OrderedListIntent();
}

class _TaskListIntent extends Intent {
  const _TaskListIntent();
}

class _HeadingIntent extends Intent {
  const _HeadingIntent(this.level);

  final int level;
}

class _ParagraphIntent extends Intent {
  const _ParagraphIntent();
}

class _RenderContext {
  const _RenderContext({
    this.list,
    this.listItem,
    this.listIndex = 0,
    this.listDepth = 0,
    this.blockQuoteDepth = 0,
  });

  final MarkflowListBlock? list;
  final MarkflowListItemBlock? listItem;
  final int listIndex;
  final int listDepth;
  final int blockQuoteDepth;

  _RenderContext copyWith({
    MarkflowListBlock? list,
    MarkflowListItemBlock? listItem,
    int? listIndex,
    int? listDepth,
    int? blockQuoteDepth,
  }) {
    return _RenderContext(
      list: list ?? this.list,
      listItem: listItem ?? this.listItem,
      listIndex: listIndex ?? this.listIndex,
      listDepth: listDepth ?? this.listDepth,
      blockQuoteDepth: blockQuoteDepth ?? this.blockQuoteDepth,
    );
  }
}

class _SmartPasteFormatter extends TextInputFormatter {
  const _SmartPasteFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final insertion = _calculateInsertion(oldValue, newValue);
    if (insertion == null || insertion.text.isEmpty) {
      return newValue;
    }

    final normalized = _normalizeListMarkers(insertion.text);
    if (normalized != insertion.text) {
      final updated = _replaceRange(
        oldValue.text,
        insertion.start,
        insertion.oldEnd,
        normalized,
      );
      final caret = insertion.start + normalized.length;
      return newValue.copyWith(
        text: updated,
        selection: TextSelection.collapsed(offset: caret),
      );
    }

    final trimmed = insertion.text.trim();
    if (!_looksLikeUrl(trimmed)) {
      return newValue;
    }

    final url = _normalizeUrl(trimmed);
    final selection = oldValue.selection;
    if (selection.isValid && !selection.isCollapsed) {
      final selectedText =
          oldValue.text.substring(selection.start, selection.end);
      final replacement = '[$selectedText]($url)';
      final updated = _replaceRange(
        oldValue.text,
        selection.start,
        selection.end,
        replacement,
      );
      final caret = selection.start + replacement.length;
      return newValue.copyWith(
        text: updated,
        selection: TextSelection.collapsed(offset: caret),
      );
    }

    final replacement = '<$url>';
    final updated = _replaceRange(
      oldValue.text,
      insertion.start,
      insertion.oldEnd,
      replacement,
    );
    final caret = insertion.start + replacement.length;
    return newValue.copyWith(
      text: updated,
      selection: TextSelection.collapsed(offset: caret),
    );
  }
}

class _AutoPairFormatter extends TextInputFormatter {
  const _AutoPairFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final insertion = _calculateInsertion(oldValue, newValue);
    if (insertion == null || insertion.text.isEmpty) {
      return newValue;
    }
    if (!oldValue.selection.isValid || !oldValue.selection.isCollapsed) {
      return newValue;
    }
    if (insertion.text.length != 1) {
      return newValue;
    }

    final char = insertion.text;
    String? replacement;
    int caretOffset = insertion.start + 1;
    if (char == '[') {
      replacement = '[]()';
      caretOffset = insertion.start + 1;
    } else if (char == '_' || char == '`' || char == '*') {
      replacement = '$char$char';
    }

    if (replacement == null) {
      return newValue;
    }

    final updated = _replaceRange(
      oldValue.text,
      insertion.start,
      insertion.oldEnd,
      replacement,
    );
    return newValue.copyWith(
      text: updated,
      selection: TextSelection.collapsed(offset: caretOffset),
    );
  }
}

class _TextInsertion {
  const _TextInsertion({
    required this.start,
    required this.oldEnd,
    required this.newEnd,
    required this.text,
  });

  final int start;
  final int oldEnd;
  final int newEnd;
  final String text;
}

_TextInsertion? _calculateInsertion(
  TextEditingValue oldValue,
  TextEditingValue newValue,
) {
  final oldText = oldValue.text;
  final newText = newValue.text;

  var prefix = 0;
  while (prefix < oldText.length &&
      prefix < newText.length &&
      oldText[prefix] == newText[prefix]) {
    prefix += 1;
  }

  var suffix = 0;
  while (suffix < oldText.length - prefix &&
      suffix < newText.length - prefix &&
      oldText[oldText.length - 1 - suffix] ==
          newText[newText.length - 1 - suffix]) {
    suffix += 1;
  }

  final oldEnd = oldText.length - suffix;
  final newEnd = newText.length - suffix;
  if (newEnd < prefix) {
    return null;
  }
  final inserted = newText.substring(prefix, newEnd);
  return _TextInsertion(
    start: prefix,
    oldEnd: oldEnd,
    newEnd: newEnd,
    text: inserted,
  );
}

String _replaceRange(String source, int start, int end, String replacement) {
  return source.substring(0, start) +
      replacement +
      source.substring(end);
}

String _normalizeListMarkers(String text) {
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.startsWith('* ')) {
      lines[i] = '- ${line.substring(2)}';
    } else if (line.startsWith('+ ')) {
      lines[i] = '- ${line.substring(2)}';
    }
  }
  return lines.join('\n');
}

bool _looksLikeUrl(String text) {
  return RegExp(r'^(https?:\/\/|www\.)\S+$').hasMatch(text);
}

String _normalizeUrl(String text) {
  if (text.startsWith('www.')) {
    return 'https://$text';
  }
  return text;
}
