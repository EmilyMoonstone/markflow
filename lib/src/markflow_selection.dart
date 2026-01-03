/// Selection and position types for editor state.
import 'markflow_id.dart';

/// A location inside a text block.
class MarkflowPosition {
  const MarkflowPosition({required this.blockId, required this.offset});

  /// The block containing the caret.
  final MarkflowBlockId blockId;

  /// The character offset in the block's plain text.
  final int offset;

  /// Returns a copy with updated values.
  MarkflowPosition copyWith({MarkflowBlockId? blockId, int? offset}) {
    return MarkflowPosition(
      blockId: blockId ?? this.blockId,
      offset: offset ?? this.offset,
    );
  }

  /// Debug serialization for tests and diagnostics.
  Map<String, Object?> toDebugJson() => {
        'blockId': blockId.value,
        'offset': offset,
      };
}

/// Selection range between two positions.
class MarkflowSelection {
  const MarkflowSelection({required this.anchor, required this.focus});

  /// The anchor end of the selection.
  final MarkflowPosition anchor;

  /// The focus end of the selection.
  final MarkflowPosition focus;

  /// True when the selection has zero length.
  bool get isCollapsed =>
      anchor.blockId == focus.blockId && anchor.offset == focus.offset;

  /// Returns a copy with updated values.
  MarkflowSelection copyWith({
    MarkflowPosition? anchor,
    MarkflowPosition? focus,
  }) {
    return MarkflowSelection(
      anchor: anchor ?? this.anchor,
      focus: focus ?? this.focus,
    );
  }

  /// Convenience constructor for a collapsed selection.
  static MarkflowSelection collapsed(MarkflowPosition position) {
    return MarkflowSelection(anchor: position, focus: position);
  }

  /// Debug serialization for tests and diagnostics.
  Map<String, Object?> toDebugJson() => {
        'anchor': anchor.toDebugJson(),
        'focus': focus.toDebugJson(),
      };
}
