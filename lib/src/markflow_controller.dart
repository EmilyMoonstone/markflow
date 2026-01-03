/// Controller coordinating document state, selection, and commands.
import 'package:flutter/widgets.dart';

import 'markflow_commands.dart';
import 'markflow_document.dart';
import 'markflow_history.dart';
import 'markflow_selection.dart';
import 'markdown_normalization.dart';
import 'markdown/markdown_parser.dart';
import 'markdown/markdown_serializer.dart';
import 'markdown/markdown_config.dart';
import 'markflow_block.dart';
import 'markflow_id.dart';

/// Central coordinator for a markflow document.
///
/// The controller owns the document state, selection, undo/redo history, and
/// Markdown import/export. UI widgets listen to it and dispatch commands
/// through [applyCommand] for deterministic updates.
class MarkflowController extends ChangeNotifier {
  MarkflowController({
    MarkflowDocument? document,
    MarkflowSelection? selection,
    MarkflowHistory? history,
    MarkflowMarkdownConfig markdownConfig = const MarkflowMarkdownConfig(),
  })  : _document = document ?? MarkflowDocument.empty(),
        _selection = selection,
        _history = history ?? MarkflowHistory(),
        _markdownConfig = markdownConfig;

  /// Build a controller from Markdown input.
  ///
  /// The Markdown is normalized before parsing. Use [markdownConfig] to
  /// select a CommonMark or GFM dialect and incremental parsing behavior.
  factory MarkflowController.fromMarkdown(
    String markdown, {
    MarkflowMarkdownConfig markdownConfig = const MarkflowMarkdownConfig(),
  }) {
    final normalized = normalizeMarkdown(markdown);
    final document = parseMarkdownToDocument(
      normalized,
      config: markdownConfig,
    );
    final selection = _initialSelection(document);
    final controller = MarkflowController(
      document: document,
      selection: selection,
      markdownConfig: markdownConfig,
    );
    controller._sourceMarkdown = normalized;
    controller._isDirty = false;
    return controller;
  }

  MarkflowDocument _document;
  MarkflowSelection? _selection;
  final MarkflowHistory _history;
  final MarkflowMarkdownConfig _markdownConfig;
  String _sourceMarkdown = '';
  bool _isDirty = true;

  /// Current document model.
  MarkflowDocument get document => _document;

  /// Current selection within the document, if any.
  MarkflowSelection? get selection => _selection;

  /// Markdown parsing configuration used by this controller.
  MarkflowMarkdownConfig get markdownConfig => _markdownConfig;

  /// Returns true when undo history is available.
  bool get canUndo => _history.canUndo;

  /// Returns true when redo history is available.
  bool get canRedo => _history.canRedo;

  /// Replace the document with parsed Markdown content.
  ///
  /// This clears undo/redo history and resets the selection.
  void importMarkdown(String markdown) {
    final normalized = normalizeMarkdown(markdown);
    _sourceMarkdown = normalized;
    _document = parseMarkdownToDocument(
      normalized,
      config: _markdownConfig,
    );
    _selection = _initialSelection(_document);
    _history.clear();
    _isDirty = false;
    notifyListeners();
  }

  void importMarkdownBlocks(List<String> blocks) {
    _document = parseMarkdownBlocksToDocument(
      blocks,
      config: _markdownConfig,
    );
    _selection = _initialSelection(_document);
    _history.clear();
    _isDirty = true;
    notifyListeners();
  }

  /// Export the current document to normalized Markdown.
  String exportMarkdown() {
    if (!_isDirty && _sourceMarkdown.isNotEmpty) {
      return _sourceMarkdown;
    }
    return serializeDocumentToMarkdown(_document);
  }

  /// Apply a [MarkflowCommand] and record it in history.
  ///
  /// If the command does not change the document, nothing is recorded.
  void applyCommand(MarkflowCommand command) {
    final before = MarkflowEditingValue.capture(_document, _selection);
    final result = command.apply(_document);
    if (!result.didChange) {
      return;
    }
    _history.record(before);
    _selection = result.selection ?? _selection;
    _isDirty = true;
    notifyListeners();
  }

  /// Undo the most recent change, if any.
  void undo() {
    final previous = _history.undo(
      MarkflowEditingValue.capture(_document, _selection),
    );
    if (previous == null) {
      return;
    }
    _document = previous.document;
    _selection = previous.selection;
    _isDirty = true;
    notifyListeners();
  }

  /// Redo the most recently undone change, if any.
  void redo() {
    final next = _history.redo(
      MarkflowEditingValue.capture(_document, _selection),
    );
    if (next == null) {
      return;
    }
    _document = next.document;
    _selection = next.selection;
    _isDirty = true;
    notifyListeners();
  }

  /// Replace the current selection and notify listeners.
  void setSelection(MarkflowSelection? selection) {
    _selection = selection;
    notifyListeners();
  }

  /// Set a selection from two positions (anchor and focus).
  void setSelectionRange(MarkflowPosition anchor, MarkflowPosition focus) {
    _selection = MarkflowSelection(anchor: anchor, focus: focus);
    notifyListeners();
  }

  /// Convert a text block to a paragraph.
  void convertBlockToParagraph(MarkflowBlockId blockId) {
    applyCommand(
      ConvertBlockCommand(
        blockId: blockId,
        kind: MarkflowBlockKind.paragraph,
      ),
    );
  }

  /// Convert a text block to a heading of the given level.
  void convertBlockToHeading(MarkflowBlockId blockId, int level) {
    applyCommand(
      ConvertBlockCommand(
        blockId: blockId,
        kind: MarkflowBlockKind.heading,
        headingLevel: level,
      ),
    );
  }

  /// Insert a custom block after the provided block id.
  ///
  /// The Markdown is normalized before storage to preserve stable round-trips.
  void insertCustomBlockAfter(
    MarkflowBlockId blockId, {
    required String markdown,
    String? debugLabel,
  }) {
    applyCommand(
      InsertCustomBlockCommand(
        afterBlockId: blockId,
        markdown: markdown,
        debugLabel: debugLabel,
      ),
    );
  }
}

MarkflowSelection? _initialSelection(MarkflowDocument document) {
  if (document.blocks.isEmpty) {
    return null;
  }
  final block = document.blocks.first;
  return MarkflowSelection.collapsed(
    MarkflowPosition(blockId: block.id, offset: 0),
  );
}
