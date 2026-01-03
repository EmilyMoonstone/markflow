/// Undo/redo history support for document edits.
import 'markflow_document.dart';
import 'markflow_selection.dart';

/// Snapshot of the document and selection used by history stacks.
class MarkflowEditingValue {
  MarkflowEditingValue(this.document, this.selection);

  /// Snapshot of the document.
  final MarkflowDocument document;

  /// Snapshot of the selection.
  final MarkflowSelection? selection;

  /// Capture a deep copy of [document] and selection.
  factory MarkflowEditingValue.capture(
    MarkflowDocument document,
    MarkflowSelection? selection,
  ) {
    return MarkflowEditingValue(
      document.clone(),
      selection,
    );
  }
}

/// Bounded undo/redo stack.
class MarkflowHistory {
  MarkflowHistory({this.maxEntries = 100});

  /// Maximum history length.
  final int maxEntries;

  final List<MarkflowEditingValue> _undoStack = [];
  final List<MarkflowEditingValue> _redoStack = [];

  /// True when there is a state to undo.
  bool get canUndo => _undoStack.isNotEmpty;

  /// True when there is a state to redo.
  bool get canRedo => _redoStack.isNotEmpty;

  /// Clears undo and redo stacks.
  void clear() {
    _undoStack.clear();
    _redoStack.clear();
  }

  /// Record a new history entry.
  void record(MarkflowEditingValue value) {
    _undoStack.add(value);
    if (_undoStack.length > maxEntries) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  /// Pop a previous state, pushing the current state to redo.
  MarkflowEditingValue? undo(MarkflowEditingValue current) {
    if (!canUndo) {
      return null;
    }
    _redoStack.add(current);
    return _undoStack.removeLast();
  }

  /// Reapply the most recently undone state.
  MarkflowEditingValue? redo(MarkflowEditingValue current) {
    if (!canRedo) {
      return null;
    }
    _undoStack.add(current);
    return _redoStack.removeLast();
  }
}
