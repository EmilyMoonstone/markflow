/// Editing commands that transform a MarkflowDocument.
import 'markflow_block.dart';
import 'markflow_document.dart';
import 'markflow_id.dart';
import 'markflow_inline.dart';
import 'markflow_selection.dart';
import 'markdown_normalization.dart';

/// Result of applying a command, including optional selection updates.
class MarkflowCommandResult {
  const MarkflowCommandResult({this.selection, this.didChange = true});

  /// Updated selection after applying the command.
  final MarkflowSelection? selection;

  /// Whether the document was mutated.
  final bool didChange;

  factory MarkflowCommandResult.noChange() =>
      const MarkflowCommandResult(didChange: false);
}

/// Base class for document-editing commands.
abstract class MarkflowCommand {
  const MarkflowCommand();

  /// Apply the command to [document].
  MarkflowCommandResult apply(MarkflowDocument document);
}

/// Inserts plain text into a text block.
class InsertTextCommand extends MarkflowCommand {
  const InsertTextCommand({
    required this.blockId,
    required this.offset,
    required this.text,
  });

  final MarkflowBlockId blockId;
  final int offset;
  final String text;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    if (text.isEmpty) {
      return MarkflowCommandResult.noChange();
    }
    final index = document.indexOfBlockId(blockId);
    if (index == -1) {
      return MarkflowCommandResult.noChange();
    }
    final block = document.blocks[index];
    if (block is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    final plainText = block.plainText;
    if (offset < 0 || offset > plainText.length) {
      return MarkflowCommandResult.noChange();
    }
    final updatedText = plainText.replaceRange(offset, offset, text);
    final updatedBlock = block.copyWith(
      inline: inlineFromPlainText(updatedText),
    );
    document.replaceBlockAt(index, updatedBlock);
    final position = MarkflowPosition(
      blockId: blockId,
      offset: offset + text.length,
    );
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(position),
    );
  }
}

/// Deletes a text range from a text block.
class DeleteTextCommand extends MarkflowCommand {
  const DeleteTextCommand({
    required this.blockId,
    required this.startOffset,
    required this.endOffset,
  }) : assert(endOffset >= startOffset);

  final MarkflowBlockId blockId;
  final int startOffset;
  final int endOffset;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    if (startOffset == endOffset) {
      return MarkflowCommandResult.noChange();
    }
    final index = document.indexOfBlockId(blockId);
    if (index == -1) {
      return MarkflowCommandResult.noChange();
    }
    final block = document.blocks[index];
    if (block is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    final plainText = block.plainText;
    if (startOffset < 0 || endOffset > plainText.length) {
      return MarkflowCommandResult.noChange();
    }
    final updatedText = plainText.replaceRange(startOffset, endOffset, '');
    final updatedBlock = block.copyWith(
      inline: inlineFromPlainText(updatedText),
    );
    document.replaceBlockAt(index, updatedBlock);
    final position = MarkflowPosition(
      blockId: blockId,
      offset: startOffset,
    );
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(position),
    );
  }
}

/// Splits a text block into two blocks at the given offset.
class SplitBlockCommand extends MarkflowCommand {
  const SplitBlockCommand({required this.blockId, required this.offset});

  final MarkflowBlockId blockId;
  final int offset;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final index = document.indexOfBlockId(blockId);
    if (index == -1) {
      return MarkflowCommandResult.noChange();
    }
    final block = document.blocks[index];
    if (block is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    final plainText = block.plainText;
    if (offset < 0 || offset > plainText.length) {
      return MarkflowCommandResult.noChange();
    }
    final beforeText = plainText.substring(0, offset);
    final afterText = plainText.substring(offset);
    final updatedBlock = block.copyWith(
      inline: inlineFromPlainText(beforeText),
    );
    final newBlockId = document.allocateBlockId();
    final newBlock = block.copyWith(
      id: newBlockId,
      inline: inlineFromPlainText(afterText),
    );
    document.replaceBlockAt(index, updatedBlock);
    document.insertBlockAt(index + 1, newBlock);
    final position = MarkflowPosition(blockId: newBlockId, offset: 0);
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(position),
    );
  }
}

/// Merges two adjacent text blocks of the same runtime type.
class MergeBlocksCommand extends MarkflowCommand {
  const MergeBlocksCommand({
    required this.firstBlockId,
    required this.secondBlockId,
  });

  final MarkflowBlockId firstBlockId;
  final MarkflowBlockId secondBlockId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final firstIndex = document.indexOfBlockId(firstBlockId);
    final secondIndex = document.indexOfBlockId(secondBlockId);
    if (firstIndex == -1 || secondIndex == -1) {
      return MarkflowCommandResult.noChange();
    }
    if (secondIndex != firstIndex + 1) {
      return MarkflowCommandResult.noChange();
    }
    final first = document.blocks[firstIndex];
    final second = document.blocks[secondIndex];
    if (first is! MarkflowTextBlock || second is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    if (first.runtimeType != second.runtimeType) {
      return MarkflowCommandResult.noChange();
    }
    final mergedText = first.plainText + second.plainText;
    final updatedBlock = first.copyWith(
      inline: inlineFromPlainText(mergedText),
    );
    document.replaceBlockAt(firstIndex, updatedBlock);
    document.removeBlockAt(secondIndex);
    final position = MarkflowPosition(
      blockId: firstBlockId,
      offset: first.plainText.length,
    );
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(position),
    );
  }
}

/// Replaces the inline content of a text block.
class ReplaceTextBlockCommand extends MarkflowCommand {
  const ReplaceTextBlockCommand({
    required this.blockId,
    required this.inline,
  });

  final MarkflowBlockId blockId;
  final List<MarkflowInlineNode> inline;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(blockId);
    if (block is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    final updatedBlock = block.copyWith(inline: inline);
    final didReplace = document.replaceBlockById(blockId, updatedBlock);
    if (!didReplace) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

/// Splits a text block while preserving its block type.
class SplitTextBlockCommand extends MarkflowCommand {
  const SplitTextBlockCommand({
    required this.blockId,
    required this.offset,
  });

  final MarkflowBlockId blockId;
  final int offset;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(blockId);
    if (block is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    final plainText = block.plainText;
    if (offset < 0 || offset > plainText.length) {
      return MarkflowCommandResult.noChange();
    }
    final beforeText = plainText.substring(0, offset);
    final afterText = plainText.substring(offset);
    final updatedBlock = block.copyWith(
      inline: inlineFromPlainText(beforeText),
    );
    final newBlockId = document.allocateBlockId();
    final newBlock = block.copyWith(
      id: newBlockId,
      inline: inlineFromPlainText(afterText),
    );
    final replaced = document.replaceBlockById(blockId, updatedBlock);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    final inserted = document.insertBlockAfter(blockId, newBlock);
    if (!inserted) {
      return MarkflowCommandResult.noChange();
    }
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(
        MarkflowPosition(blockId: newBlockId, offset: 0),
      ),
    );
  }
}

/// Merges two adjacent text blocks inside the document tree.
class MergeTextBlocksCommand extends MarkflowCommand {
  const MergeTextBlocksCommand({
    required this.firstBlockId,
    required this.secondBlockId,
  });

  final MarkflowBlockId firstBlockId;
  final MarkflowBlockId secondBlockId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final first = document.findBlockById(firstBlockId);
    final second = document.findBlockById(secondBlockId);
    if (first is! MarkflowTextBlock || second is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    final merged = document.mergeAdjacentTextBlocks(firstBlockId, secondBlockId);
    if (!merged) {
      return MarkflowCommandResult.noChange();
    }
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(
        MarkflowPosition(
          blockId: firstBlockId,
          offset: first.plainText.length,
        ),
      ),
    );
  }
}

/// Converts a text block into another text block type.
class ConvertBlockCommand extends MarkflowCommand {
  const ConvertBlockCommand({
    required this.blockId,
    required this.kind,
    this.headingLevel = 1,
  });

  final MarkflowBlockId blockId;
  final MarkflowBlockKind kind;
  final int headingLevel;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(blockId);
    if (block is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    MarkflowTextBlock updated;
    switch (kind) {
      case MarkflowBlockKind.paragraph:
        updated = MarkflowParagraphBlock(id: block.id, inline: block.inline);
        break;
      case MarkflowBlockKind.heading:
        updated = MarkflowHeadingBlock(
          id: block.id,
          level: headingLevel.clamp(1, 6),
          inline: block.inline,
        );
        break;
      default:
        return MarkflowCommandResult.noChange();
    }
    final replaced = document.replaceBlockById(blockId, updated);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(
        MarkflowPosition(blockId: blockId, offset: updated.plainText.length),
      ),
    );
  }
}

/// Splits a list item into a new list item.
class SplitListItemCommand extends MarkflowCommand {
  const SplitListItemCommand({
    required this.listItemId,
    required this.blockId,
    required this.offset,
  });

  final MarkflowBlockId listItemId;
  final MarkflowBlockId blockId;
  final int offset;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(blockId);
    if (block is! MarkflowTextBlock) {
      return MarkflowCommandResult.noChange();
    }
    final plainText = block.plainText;
    if (offset < 0 || offset > plainText.length) {
      return MarkflowCommandResult.noChange();
    }
    final beforeText = plainText.substring(0, offset);
    final afterText = plainText.substring(offset);
    final updatedBlock = block.copyWith(
      inline: inlineFromPlainText(beforeText),
    );
    final replaced = document.replaceBlockById(blockId, updatedBlock);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    final paragraphId = document.allocateBlockId();
    final newParagraph = MarkflowParagraphBlock(
      id: paragraphId,
      inline: inlineFromPlainText(afterText),
    );
    final newListItem = MarkflowListItemBlock(
      id: document.allocateBlockId(),
      children: [newParagraph],
    );
    final inserted = document.insertListItemAfter(listItemId, newListItem);
    if (!inserted) {
      return MarkflowCommandResult.noChange();
    }
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(
        MarkflowPosition(blockId: paragraphId, offset: 0),
      ),
    );
  }
}

/// Merges two consecutive list items.
class MergeListItemsCommand extends MarkflowCommand {
  const MergeListItemsCommand({
    required this.firstItemId,
    required this.secondItemId,
  });

  final MarkflowBlockId firstItemId;
  final MarkflowBlockId secondItemId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final firstItem = document.listItemById(firstItemId);
    final secondItem = document.listItemById(secondItemId);
    if (firstItem == null || secondItem == null) {
      return MarkflowCommandResult.noChange();
    }
    final firstParagraph = _firstParagraph(firstItem.children);
    final secondParagraph = _firstParagraph(secondItem.children);
    if (firstParagraph == null || secondParagraph == null) {
      return MarkflowCommandResult.noChange();
    }
    final mergedText =
        firstParagraph.plainText + secondParagraph.plainText;
    final updatedParagraph = firstParagraph.copyWith(
      inline: inlineFromPlainText(mergedText),
    );
    final updatedChildren = <MarkflowBlock>[
      updatedParagraph,
      ...firstItem.children.where((child) => child.id != firstParagraph.id),
      ...secondItem.children.where((child) => child.id != secondParagraph.id),
    ];
    final updatedItem = firstItem.copyWith(children: updatedChildren);
    final replaced = document.replaceListItemById(firstItemId, updatedItem);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    final removed = document.removeListItemById(secondItemId);
    if (!removed) {
      return MarkflowCommandResult.noChange();
    }
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(
        MarkflowPosition(
          blockId: updatedParagraph.id,
          offset: updatedParagraph.plainText.length,
        ),
      ),
    );
  }
}

/// Exits a list item and inserts a paragraph after its list.
class ExitListItemCommand extends MarkflowCommand {
  const ExitListItemCommand({required this.listItemId});

  final MarkflowBlockId listItemId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final listItem = document.listItemById(listItemId);
    if (listItem == null) {
      return MarkflowCommandResult.noChange();
    }
    final paragraph = _firstParagraph(listItem.children) ??
        MarkflowParagraphBlock(
          id: document.allocateBlockId(),
          inline: const [MarkflowInlineText('')],
        );
    final newParagraph = MarkflowParagraphBlock(
      id: document.allocateBlockId(),
      inline: paragraph.inline,
    );
    final listBlockId = document.listBlockIdByItemId(listItemId);
    if (listBlockId == null) {
      return MarkflowCommandResult.noChange();
    }
    final inserted = document.insertBlockAfter(listBlockId, newParagraph);
    if (!inserted) {
      return MarkflowCommandResult.noChange();
    }
    final removed = document.removeListItemById(listItemId);
    if (!removed) {
      return MarkflowCommandResult.noChange();
    }
    return MarkflowCommandResult(
      selection: MarkflowSelection.collapsed(
        MarkflowPosition(blockId: newParagraph.id, offset: 0),
      ),
    );
  }
}

/// Wraps or unwraps a block in a blockquote.
class ToggleBlockQuoteCommand extends MarkflowCommand {
  const ToggleBlockQuoteCommand({required this.blockId});

  final MarkflowBlockId blockId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(blockId);
    if (block == null) {
      return MarkflowCommandResult.noChange();
    }
    final parentQuote = document.findParentBlockQuote(blockId);
    if (parentQuote != null) {
      final unwrapped = document.replaceBlockWithBlocks(
        parentQuote.blockQuote.id,
        parentQuote.blockQuote.children,
      );
      if (!unwrapped) {
        return MarkflowCommandResult.noChange();
      }
      return const MarkflowCommandResult();
    }
    final quote = MarkflowBlockQuoteBlock(
      id: document.allocateBlockId(),
      children: [block],
    );
    final replaced = document.replaceBlockById(blockId, quote);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

/// Toggles a text block into a fenced code block.
class ToggleCodeBlockCommand extends MarkflowCommand {
  const ToggleCodeBlockCommand({required this.blockId});

  final MarkflowBlockId blockId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(blockId);
    if (block == null) {
      return MarkflowCommandResult.noChange();
    }
    if (block is MarkflowCodeBlock) {
      final paragraph = MarkflowParagraphBlock(
        id: block.id,
        inline: inlineFromPlainText(block.code),
      );
      final replaced = document.replaceBlockById(blockId, paragraph);
      if (!replaced) {
        return MarkflowCommandResult.noChange();
      }
      return const MarkflowCommandResult();
    }
    if (block is MarkflowTextBlock) {
      final codeBlock = MarkflowCodeBlock(
        id: block.id,
        code: block.plainText,
        fenced: true,
      );
      final replaced = document.replaceBlockById(blockId, codeBlock);
      if (!replaced) {
        return MarkflowCommandResult.noChange();
      }
      return const MarkflowCommandResult();
    }
    return MarkflowCommandResult.noChange();
  }
}

/// Inserts a thematic break after a given block.
class InsertThematicBreakCommand extends MarkflowCommand {
  const InsertThematicBreakCommand({required this.afterBlockId});

  final MarkflowBlockId afterBlockId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final inserted = document.insertBlockAfter(
      afterBlockId,
      MarkflowThematicBreakBlock(id: document.allocateBlockId()),
    );
    if (!inserted) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

/// Inserts a custom Markdown block after a given block.
class InsertCustomBlockCommand extends MarkflowCommand {
  const InsertCustomBlockCommand({
    required this.afterBlockId,
    required this.markdown,
    this.debugLabel,
  });

  final MarkflowBlockId afterBlockId;
  final String markdown;
  final String? debugLabel;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final normalized = normalizeMarkdown(markdown);
    final inserted = document.insertBlockAfter(
      afterBlockId,
      MarkflowCustomBlock(
        id: document.allocateBlockId(),
        markdown: normalized,
        debugLabel: debugLabel,
      ),
    );
    if (!inserted) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

/// Converts top-level blocks into a list block.
class ConvertTopLevelBlocksToListCommand extends MarkflowCommand {
  const ConvertTopLevelBlocksToListCommand({
    required this.blockIds,
    required this.ordered,
    this.taskState,
  });

  final List<MarkflowBlockId> blockIds;
  final bool ordered;
  final MarkflowTaskState? taskState;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    if (blockIds.isEmpty) {
      return MarkflowCommandResult.noChange();
    }
    final indices = blockIds
        .map(document.indexOfBlockId)
        .where((index) => index != -1)
        .toList();
    if (indices.length != blockIds.length) {
      return MarkflowCommandResult.noChange();
    }
    indices.sort();
    final start = indices.first;
    final end = indices.last;
    if (end < start || end >= document.blocks.length) {
      return MarkflowCommandResult.noChange();
    }
    final range = document.blocks.sublist(start, end + 1);
    if (range.any((block) => block is MarkflowListBlock)) {
      return MarkflowCommandResult.noChange();
    }

    final items = <MarkflowListItemBlock>[];
    for (final block in range) {
      items.add(
        MarkflowListItemBlock(
          id: document.allocateBlockId(),
          children: [block],
          taskState: taskState,
        ),
      );
    }

    final list = MarkflowListBlock(
      id: document.allocateBlockId(),
      ordered: ordered,
      start: ordered ? 1 : null,
      tight: true,
      items: items,
    );

    for (var index = end; index >= start; index--) {
      document.removeBlockAt(index);
    }
    document.insertBlockAt(start, list);
    return const MarkflowCommandResult();
  }
}

/// Wraps top-level blocks in a blockquote container.
class WrapTopLevelBlocksInBlockQuoteCommand extends MarkflowCommand {
  const WrapTopLevelBlocksInBlockQuoteCommand({required this.blockIds});

  final List<MarkflowBlockId> blockIds;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    if (blockIds.isEmpty) {
      return MarkflowCommandResult.noChange();
    }
    final indices = blockIds
        .map(document.indexOfBlockId)
        .where((index) => index != -1)
        .toList();
    if (indices.length != blockIds.length) {
      return MarkflowCommandResult.noChange();
    }
    indices.sort();
    final start = indices.first;
    final end = indices.last;
    if (end < start || end >= document.blocks.length) {
      return MarkflowCommandResult.noChange();
    }
    final range = document.blocks.sublist(start, end + 1);

    final quote = MarkflowBlockQuoteBlock(
      id: document.allocateBlockId(),
      children: range,
    );

    for (var index = end; index >= start; index--) {
      document.removeBlockAt(index);
    }
    document.insertBlockAt(start, quote);
    return const MarkflowCommandResult();
  }
}

/// Updates a list to ordered/unordered/task state.
class UpdateListKindCommand extends MarkflowCommand {
  const UpdateListKindCommand({
    required this.listId,
    required this.ordered,
    this.taskState,
  });

  final MarkflowBlockId listId;
  final bool ordered;
  final MarkflowTaskState? taskState;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(listId);
    if (block is! MarkflowListBlock) {
      return MarkflowCommandResult.noChange();
    }
    final updatedItems = block.items
        .map(
          (item) => item.copyWith(
            taskState: taskState,
          ),
        )
        .toList();
    final updated = block.copyWith(
      ordered: ordered,
      start: ordered ? (block.start ?? 1) : null,
      items: updatedItems,
    );
    final replaced = document.replaceBlockById(listId, updated);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

/// Unwraps a list into its child blocks.
class UnwrapListCommand extends MarkflowCommand {
  const UnwrapListCommand({required this.listId});

  final MarkflowBlockId listId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final block = document.findBlockById(listId);
    if (block is! MarkflowListBlock) {
      return MarkflowCommandResult.noChange();
    }
    final replacements = <MarkflowBlock>[];
    for (final item in block.items) {
      replacements.addAll(item.children);
    }
    if (replacements.isEmpty) {
      return MarkflowCommandResult.noChange();
    }
    final replaced = document.replaceBlockWithBlocks(listId, replacements);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

/// Indents a list item under the previous sibling.
class IndentListItemCommand extends MarkflowCommand {
  const IndentListItemCommand({required this.listItemId});

  final MarkflowBlockId listItemId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final location = document.findListItemLocation(listItemId);
    if (location == null) {
      return MarkflowCommandResult.noChange();
    }
    if (location.listIndex == 0) {
      return MarkflowCommandResult.noChange();
    }

    final list = location.list;
    final prevItem = list.items[location.listIndex - 1];
    final item = location.item;

    final updatedItems = List<MarkflowListItemBlock>.from(list.items);
    updatedItems.removeAt(location.listIndex);

    final prevChildren = List<MarkflowBlock>.from(prevItem.children);
    final nestedInfo = _findTailList(prevChildren, list.ordered);
    final MarkflowListBlock updatedNested;
    if (nestedInfo != null) {
      updatedNested = nestedInfo.list.copyWith(
        items: [...nestedInfo.list.items, item],
      );
      prevChildren[nestedInfo.index] = updatedNested;
    } else {
      updatedNested = MarkflowListBlock(
        id: document.allocateBlockId(),
        ordered: list.ordered,
        start: list.ordered ? 1 : null,
        tight: list.tight,
        items: [item],
      );
      prevChildren.add(updatedNested);
    }

    final updatedPrevItem = prevItem.copyWith(children: prevChildren);
    updatedItems[location.listIndex - 1] = updatedPrevItem;

    final updatedList = list.copyWith(items: updatedItems);
    final replaced = document.replaceBlockById(list.id, updatedList);
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

/// Outdents a list item to the parent list level.
class OutdentListItemCommand extends MarkflowCommand {
  const OutdentListItemCommand({required this.listItemId});

  final MarkflowBlockId listItemId;

  @override
  MarkflowCommandResult apply(MarkflowDocument document) {
    final location = document.findListItemLocation(listItemId);
    if (location == null) {
      return MarkflowCommandResult.noChange();
    }
    final parentList = location.parentList;
    final parentItem = location.parentListItem;
    final parentIndex = location.parentListIndex;
    if (parentList == null || parentItem == null || parentIndex == null) {
      return MarkflowCommandResult.noChange();
    }

    final list = location.list;
    final item = location.item;

    final updatedCurrentItems = List<MarkflowListItemBlock>.from(list.items);
    updatedCurrentItems.removeAt(location.listIndex);
    final updatedCurrentList = updatedCurrentItems.isEmpty
        ? null
        : list.copyWith(items: updatedCurrentItems);

    final parentChildren = List<MarkflowBlock>.from(parentItem.children);
    final listIndex = parentChildren.indexWhere(
      (child) => child is MarkflowListBlock && child.id == list.id,
    );
    if (listIndex == -1) {
      return MarkflowCommandResult.noChange();
    }
    if (updatedCurrentList == null) {
      parentChildren.removeAt(listIndex);
    } else {
      parentChildren[listIndex] = updatedCurrentList;
    }
    final updatedParentItem = parentItem.copyWith(children: parentChildren);

    final parentItems = List<MarkflowListItemBlock>.from(parentList.items);
    parentItems[parentIndex] = updatedParentItem;
    parentItems.insert(parentIndex + 1, item);

    final updatedParentList = parentList.copyWith(items: parentItems);
    final replaced = document.replaceBlockById(
      parentList.id,
      updatedParentList,
    );
    if (!replaced) {
      return MarkflowCommandResult.noChange();
    }
    return const MarkflowCommandResult();
  }
}

MarkflowTextBlock? _firstParagraph(List<MarkflowBlock> blocks) {
  for (final block in blocks) {
    if (block is MarkflowTextBlock) {
      return block;
    }
  }
  return null;
}

class _TailListInfo {
  const _TailListInfo(this.list, this.index);

  final MarkflowListBlock list;
  final int index;
}

_TailListInfo? _findTailList(List<MarkflowBlock> children, bool ordered) {
  if (children.isEmpty) {
    return null;
  }
  final lastIndex = children.length - 1;
  final last = children[lastIndex];
  if (last is MarkflowListBlock && last.ordered == ordered) {
    return _TailListInfo(last, lastIndex);
  }
  return null;
}
