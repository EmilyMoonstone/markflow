/// Document model with tree traversal and mutation helpers.
import 'dart:convert';

import 'markflow_block.dart';
import 'markflow_id.dart';
import 'markflow_inline.dart';

/// Immutable-friendly document wrapper backed by mutable block lists.
class MarkflowDocument {
  MarkflowDocument._(this._blocks, this._idGenerator);

  factory MarkflowDocument.empty({MarkflowBlockIdGenerator? idGenerator}) {
    final generator = idGenerator ?? MarkflowBlockIdGenerator();
    final block = MarkflowParagraphBlock(
      id: generator.nextId(),
      inline: const [MarkflowInlineText('')],
    );
    return MarkflowDocument._([block], generator);
  }

  factory MarkflowDocument.fromBlocks(
    List<MarkflowBlock> blocks, {
    MarkflowBlockIdGenerator? idGenerator,
  }) {
    final generator =
        idGenerator ?? MarkflowBlockIdGenerator(start: _nextIdStart(blocks));
    if (blocks.isEmpty) {
      return MarkflowDocument.empty(idGenerator: generator);
    }
    return MarkflowDocument._(List.of(blocks), generator);
  }

  factory MarkflowDocument.fromPlainText(
    String text, {
    MarkflowBlockIdGenerator? idGenerator,
  }) {
    final generator = idGenerator ?? MarkflowBlockIdGenerator();
    final trimmed = _trimTrailingNewlines(text);
    if (trimmed.isEmpty) {
      final block = MarkflowParagraphBlock(
        id: generator.nextId(),
        inline: const [MarkflowInlineText('')],
      );
      return MarkflowDocument._([block], generator);
    }

    final parts = trimmed.split(RegExp(r'\n{2,}'));
    final blocks = <MarkflowBlock>[];
    for (final part in parts) {
      blocks.add(
        MarkflowParagraphBlock(
          id: generator.nextId(),
          inline: [MarkflowInlineText(part)],
        ),
      );
    }
    return MarkflowDocument._(blocks, generator);
  }

  final List<MarkflowBlock> _blocks;
  final MarkflowBlockIdGenerator _idGenerator;

  /// Top-level blocks in the document.
  List<MarkflowBlock> get blocks => List.unmodifiable(_blocks);

  /// Allocate a new block id.
  MarkflowBlockId allocateBlockId() => _idGenerator.nextId();

  /// Returns a top-level block by id, if present.
  MarkflowBlock? blockById(MarkflowBlockId id) {
    final index = indexOfBlockId(id);
    if (index == -1) {
      return null;
    }
    return _blocks[index];
  }

  /// Returns a block by id in the entire document tree.
  MarkflowBlock? findBlockById(MarkflowBlockId id) {
    return _findBlockInList(_blocks, id);
  }

  /// Returns the index of a top-level block or -1.
  int indexOfBlockId(MarkflowBlockId id) {
    return _blocks.indexWhere((block) => block.id == id);
  }

  /// Replace a top-level block at [index].
  void replaceBlockAt(int index, MarkflowBlock block) {
    _blocks[index] = block;
  }

  /// Insert a top-level block at [index].
  void insertBlockAt(int index, MarkflowBlock block) {
    _blocks.insert(index, block);
  }

  /// Remove a top-level block at [index].
  MarkflowBlock removeBlockAt(int index) {
    return _blocks.removeAt(index);
  }

  /// Remove a top-level block by id.
  bool removeBlockById(MarkflowBlockId id) {
    final index = indexOfBlockId(id);
    if (index == -1) {
      return false;
    }
    _blocks.removeAt(index);
    return true;
  }

  /// Replace a block anywhere in the tree by id.
  bool replaceBlockById(MarkflowBlockId id, MarkflowBlock block) {
    final updated = _replaceBlockInList(_blocks, id, block);
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Replace a block with multiple blocks.
  bool replaceBlockWithBlocks(
    MarkflowBlockId id,
    List<MarkflowBlock> blocks,
  ) {
    final updated = _replaceBlockWithBlocksInList(_blocks, id, blocks);
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Insert a block after the given id anywhere in the tree.
  bool insertBlockAfter(MarkflowBlockId id, MarkflowBlock block) {
    final updated = _insertBlockAfterInList(_blocks, id, block);
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Remove a block by id anywhere in the tree.
  bool removeBlockByIdDeep(MarkflowBlockId id) {
    final updated = _removeBlockInList(_blocks, id);
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Find the list item that contains the given block id.
  MarkflowListItemBlock? findListItemContainingBlock(MarkflowBlockId blockId) {
    return _findListItemContainingBlock(_blocks, blockId);
  }

  /// Locate a list item and its parent list context.
  MarkflowListItemLocation? findListItemLocation(MarkflowBlockId listItemId) {
    return _findListItemLocation(
      _blocks,
      listItemId,
      parentList: null,
      parentListItem: null,
      parentListIndex: null,
    );
  }

  /// Returns the parent blockquote container for [blockId], if any.
  MarkflowParentBlockQuote? findParentBlockQuote(MarkflowBlockId blockId) {
    return _findParentBlockQuote(_blocks, blockId, null);
  }

  /// Replace a list item by id.
  bool replaceListItemById(
    MarkflowBlockId listItemId,
    MarkflowListItemBlock newItem,
  ) {
    final updated = _updateListItemsInBlocks(
      _blocks,
      listItemId,
      (items, index) {
        final updatedItems = List<MarkflowListItemBlock>.from(items);
        updatedItems[index] = newItem;
        return updatedItems;
      },
    );
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Insert a list item after the given item id.
  bool insertListItemAfter(
    MarkflowBlockId listItemId,
    MarkflowListItemBlock newItem,
  ) {
    final updated = _updateListItemsInBlocks(
      _blocks,
      listItemId,
      (items, index) {
        final updatedItems = List<MarkflowListItemBlock>.from(items);
        updatedItems.insert(index + 1, newItem);
        return updatedItems;
      },
    );
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Remove a list item by id.
  bool removeListItemById(MarkflowBlockId listItemId) {
    final updated = _updateListItemsInBlocks(
      _blocks,
      listItemId,
      (items, index) {
        final updatedItems = List<MarkflowListItemBlock>.from(items);
        updatedItems.removeAt(index);
        if (updatedItems.isEmpty) {
          return null;
        }
        return updatedItems;
      },
    );
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Returns a list item by id.
  MarkflowListItemBlock? listItemById(MarkflowBlockId listItemId) {
    return _findListItemInBlocks(_blocks, listItemId);
  }

  /// Returns the list containing the given item id.
  MarkflowListBlock? listByItemId(MarkflowBlockId listItemId) {
    return _findListByItemId(_blocks, listItemId);
  }

  /// Returns the block id for the list containing the item id.
  MarkflowBlockId? listBlockIdByItemId(MarkflowBlockId listItemId) {
    return _findListIdByItemId(_blocks, listItemId);
  }

  /// Returns the previous text block in document order, if any.
  MarkflowBlockId? previousTextBlockId(MarkflowBlockId id) {
    return _previousTextBlockIdInList(_blocks, id);
  }

  /// Returns the next text block in document order, if any.
  MarkflowBlockId? nextTextBlockId(MarkflowBlockId id) {
    return _nextTextBlockIdInList(_blocks, id);
  }

  /// Merge two adjacent text blocks of the same type.
  bool mergeAdjacentTextBlocks(
    MarkflowBlockId firstId,
    MarkflowBlockId secondId,
  ) {
    final updated = _mergeAdjacentInList(_blocks, firstId, secondId);
    if (updated == null) {
      return false;
    }
    _blocks
      ..clear()
      ..addAll(updated);
    return true;
  }

  /// Returns a plain text representation of the document.
  String toPlainText() {
    if (_blocks.isEmpty) {
      return '';
    }
    return _blocks.map(_blockToPlainText).join('\n\n');
  }

  /// Debug serialization for tests and diagnostics.
  Map<String, Object?> toDebugJson() => {
        'blocks': _blocks.map((block) => block.toDebugJson()).toList(),
      };

  /// Returns formatted debug JSON for diagnostics.
  String toDebugJsonString({int indent = 2}) {
    final indentString = List.filled(indent, ' ').join();
    return JsonEncoder.withIndent(indentString).convert(toDebugJson());
  }

  /// Returns a deep copy of the document.
  MarkflowDocument clone() {
    return MarkflowDocument._(
      _blocks.map((block) => block.clone()).toList(),
      _idGenerator.clone(),
    );
  }
}

String _blockToPlainText(MarkflowBlock block) {
  if (block is MarkflowTextBlock) {
    return block.plainText;
  }
  if (block is MarkflowCodeBlock) {
    return block.code;
  }
  if (block is MarkflowThematicBreakBlock) {
    return '---';
  }
  if (block is MarkflowCustomBlock) {
    return block.markdown;
  }
  if (block is MarkflowBlockQuoteBlock) {
    final quoteBody = block.children.map(_blockToPlainText).join('\n\n');
    return quoteBody
        .split('\n')
        .map((line) => '> $line')
        .join('\n');
  }
  if (block is MarkflowCalloutBlock) {
    final label = _calloutLabel(block.variant);
    final title = block.title == null ? '' : ' ${block.title}';
    final header = '[!$label]$title';
    if (block.children.isEmpty) {
      return '> $header';
    }
    final quoteBody = block.children.map(_blockToPlainText).join('\n\n');
    final content = '$header\n\n$quoteBody';
    return content
        .split('\n')
        .map((line) => line.isEmpty ? '>' : '> $line')
        .join('\n');
  }
  if (block is MarkflowListBlock) {
    return _listToPlainText(block);
  }
  if (block is MarkflowListItemBlock) {
    return block.children.map(_blockToPlainText).join('\n\n');
  }
  return '';
}

String _calloutLabel(MarkflowCalloutVariant variant) {
  switch (variant) {
    case MarkflowCalloutVariant.info:
      return 'INFO';
    case MarkflowCalloutVariant.warning:
      return 'WARNING';
    case MarkflowCalloutVariant.tip:
      return 'TIP';
    case MarkflowCalloutVariant.note:
      return 'NOTE';
  }
}

String _listToPlainText(MarkflowListBlock block) {
  final buffer = StringBuffer();
  final start = block.start ?? 1;
  for (var i = 0; i < block.items.length; i++) {
    final marker = block.ordered ? '${start + i}.' : '-';
    final itemText = _blockToPlainText(block.items[i]);
    final lines = itemText.split('\n');
    buffer.write('$marker ${lines.first}');
    for (final line in lines.skip(1)) {
      buffer.write('\n  $line');
    }
    if (i != block.items.length - 1) {
      buffer.write('\n');
    }
  }
  return buffer.toString();
}

String _trimTrailingNewlines(String text) {
  return text.replaceFirst(RegExp(r'\n+$'), '');
}

/// Location metadata for a list item within nested lists.
class MarkflowListItemLocation {
  const MarkflowListItemLocation({
    required this.list,
    required this.item,
    required this.listIndex,
    required this.parentList,
    required this.parentListItem,
    required this.parentListIndex,
  });

  /// The list containing the item.
  final MarkflowListBlock list;

  /// The list item.
  final MarkflowListItemBlock item;

  /// Index of the item within the list.
  final int listIndex;

  /// Parent list for nested lists, if any.
  final MarkflowListBlock? parentList;

  /// Parent list item containing the nested list, if any.
  final MarkflowListItemBlock? parentListItem;

  /// Index of the parent list item, if any.
  final int? parentListIndex;
}

/// Parent blockquote context for a nested block.
class MarkflowParentBlockQuote {
  const MarkflowParentBlockQuote({
    required this.blockQuote,
    required this.childIndex,
  });

  /// The parent blockquote.
  final MarkflowBlockQuoteBlock blockQuote;

  /// Index of the child within the blockquote.
  final int childIndex;
}

MarkflowBlock? _findBlockInList(List<MarkflowBlock> blocks, MarkflowBlockId id) {
  for (final block in blocks) {
    if (block.id == id) {
      return block;
    }
    if (block is MarkflowBlockQuoteBlock) {
      final found = _findBlockInList(block.children, id);
      if (found != null) {
        return found;
      }
    } else if (block is MarkflowCalloutBlock) {
      final found = _findBlockInList(block.children, id);
      if (found != null) {
        return found;
      }
    } else if (block is MarkflowListBlock) {
      for (final item in block.items) {
        if (item.id == id) {
          return item;
        }
        final found = _findBlockInList(item.children, id);
        if (found != null) {
          return found;
        }
      }
    } else if (block is MarkflowListItemBlock) {
      final found = _findBlockInList(block.children, id);
      if (found != null) {
        return found;
      }
    }
  }
  return null;
}

List<MarkflowBlock>? _replaceBlockInList(
  List<MarkflowBlock> blocks,
  MarkflowBlockId id,
  MarkflowBlock newBlock,
) {
  var changed = false;
  final updated = <MarkflowBlock>[];

  for (final block in blocks) {
    if (block.id == id) {
      updated.add(newBlock);
      changed = true;
      continue;
    }
    if (block is MarkflowBlockQuoteBlock) {
      final childUpdated = _replaceBlockInList(block.children, id, newBlock);
      if (childUpdated != null) {
        updated.add(
          MarkflowBlockQuoteBlock(
            id: block.id,
            children: childUpdated,
          ),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowCalloutBlock) {
      final childUpdated = _replaceBlockInList(block.children, id, newBlock);
      if (childUpdated != null) {
        updated.add(
          MarkflowCalloutBlock(
            id: block.id,
            variant: block.variant,
            title: block.title,
            children: childUpdated,
          ),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowListBlock) {
      final listUpdated = _replaceBlockInListBlock(block, id, newBlock);
      if (listUpdated != null) {
        updated.add(listUpdated);
        changed = true;
        continue;
      }
    } else if (block is MarkflowListItemBlock) {
      final childUpdated = _replaceBlockInList(block.children, id, newBlock);
      if (childUpdated != null) {
        updated.add(
          block.copyWith(children: childUpdated),
        );
        changed = true;
        continue;
      }
    }
    updated.add(block);
  }

  return changed ? updated : null;
}

MarkflowListBlock? _replaceBlockInListBlock(
  MarkflowListBlock list,
  MarkflowBlockId id,
  MarkflowBlock newBlock,
) {
  var changed = false;
  final updatedItems = <MarkflowListItemBlock>[];

  for (final item in list.items) {
    if (item.id == id) {
      if (newBlock is MarkflowListItemBlock) {
        updatedItems.add(newBlock);
        changed = true;
      } else {
        updatedItems.add(item);
      }
      continue;
    }
    final childUpdated = _replaceBlockInList(item.children, id, newBlock);
    if (childUpdated != null) {
      updatedItems.add(item.copyWith(children: childUpdated));
      changed = true;
    } else {
      updatedItems.add(item);
    }
  }

  return changed ? list.copyWith(items: updatedItems) : null;
}

List<MarkflowBlock>? _replaceBlockWithBlocksInList(
  List<MarkflowBlock> blocks,
  MarkflowBlockId id,
  List<MarkflowBlock> replacements,
) {
  var changed = false;
  final updated = <MarkflowBlock>[];

  for (final block in blocks) {
    if (block.id == id) {
      updated.addAll(replacements);
      changed = true;
      continue;
    }
    if (block is MarkflowBlockQuoteBlock) {
      final childUpdated =
          _replaceBlockWithBlocksInList(block.children, id, replacements);
      if (childUpdated != null) {
        updated.add(
          MarkflowBlockQuoteBlock(id: block.id, children: childUpdated),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowCalloutBlock) {
      final childUpdated =
          _replaceBlockWithBlocksInList(block.children, id, replacements);
      if (childUpdated != null) {
        updated.add(
          MarkflowCalloutBlock(
            id: block.id,
            variant: block.variant,
            title: block.title,
            children: childUpdated,
          ),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowListBlock) {
      final listUpdated =
          _replaceBlockWithBlocksInListBlock(block, id, replacements);
      if (listUpdated != null) {
        updated.add(listUpdated);
        changed = true;
        continue;
      }
    } else if (block is MarkflowListItemBlock) {
      final childUpdated =
          _replaceBlockWithBlocksInList(block.children, id, replacements);
      if (childUpdated != null) {
        updated.add(block.copyWith(children: childUpdated));
        changed = true;
        continue;
      }
    }
    updated.add(block);
  }

  return changed ? updated : null;
}

MarkflowListBlock? _replaceBlockWithBlocksInListBlock(
  MarkflowListBlock list,
  MarkflowBlockId id,
  List<MarkflowBlock> replacements,
) {
  var changed = false;
  final updatedItems = <MarkflowListItemBlock>[];

  for (final item in list.items) {
    if (item.id == id) {
      changed = true;
      continue;
    }
    final childUpdated =
        _replaceBlockWithBlocksInList(item.children, id, replacements);
    if (childUpdated != null) {
      updatedItems.add(item.copyWith(children: childUpdated));
      changed = true;
    } else {
      updatedItems.add(item);
    }
  }

  return changed ? list.copyWith(items: updatedItems) : null;
}

List<MarkflowBlock>? _insertBlockAfterInList(
  List<MarkflowBlock> blocks,
  MarkflowBlockId id,
  MarkflowBlock newBlock,
) {
  var changed = false;
  final updated = <MarkflowBlock>[];

  for (final block in blocks) {
    updated.add(block);
    if (block.id == id) {
      updated.add(newBlock);
      changed = true;
      continue;
    }
    if (block is MarkflowBlockQuoteBlock) {
      final childUpdated = _insertBlockAfterInList(block.children, id, newBlock);
      if (childUpdated != null) {
        updated[updated.length - 1] = MarkflowBlockQuoteBlock(
          id: block.id,
          children: childUpdated,
        );
        changed = true;
      }
    } else if (block is MarkflowCalloutBlock) {
      final childUpdated = _insertBlockAfterInList(block.children, id, newBlock);
      if (childUpdated != null) {
        updated[updated.length - 1] = MarkflowCalloutBlock(
          id: block.id,
          variant: block.variant,
          title: block.title,
          children: childUpdated,
        );
        changed = true;
      }
    } else if (block is MarkflowListBlock) {
      final listUpdated = _insertBlockAfterInListBlock(block, id, newBlock);
      if (listUpdated != null) {
        updated[updated.length - 1] = listUpdated;
        changed = true;
      }
    } else if (block is MarkflowListItemBlock) {
      final childUpdated = _insertBlockAfterInList(block.children, id, newBlock);
      if (childUpdated != null) {
        updated[updated.length - 1] = block.copyWith(children: childUpdated);
        changed = true;
      }
    }
  }

  return changed ? updated : null;
}

MarkflowListBlock? _insertBlockAfterInListBlock(
  MarkflowListBlock list,
  MarkflowBlockId id,
  MarkflowBlock newBlock,
) {
  var changed = false;
  final updatedItems = <MarkflowListItemBlock>[];

  for (final item in list.items) {
    var updatedItem = item;
    final childUpdated = _insertBlockAfterInList(item.children, id, newBlock);
    if (childUpdated != null) {
      updatedItem = item.copyWith(children: childUpdated);
      changed = true;
    }
    updatedItems.add(updatedItem);
  }

  return changed ? list.copyWith(items: updatedItems) : null;
}

List<MarkflowBlock>? _removeBlockInList(
  List<MarkflowBlock> blocks,
  MarkflowBlockId id,
) {
  var changed = false;
  final updated = <MarkflowBlock>[];

  for (final block in blocks) {
    if (block.id == id) {
      changed = true;
      continue;
    }
    if (block is MarkflowBlockQuoteBlock) {
      final childUpdated = _removeBlockInList(block.children, id);
      if (childUpdated != null) {
        updated.add(
          MarkflowBlockQuoteBlock(id: block.id, children: childUpdated),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowCalloutBlock) {
      final childUpdated = _removeBlockInList(block.children, id);
      if (childUpdated != null) {
        updated.add(
          MarkflowCalloutBlock(
            id: block.id,
            variant: block.variant,
            title: block.title,
            children: childUpdated,
          ),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowListBlock) {
      final listUpdated = _removeBlockInListBlock(block, id);
      if (listUpdated != null) {
        updated.add(listUpdated);
        changed = true;
        continue;
      }
    } else if (block is MarkflowListItemBlock) {
      final childUpdated = _removeBlockInList(block.children, id);
      if (childUpdated != null) {
        updated.add(block.copyWith(children: childUpdated));
        changed = true;
        continue;
      }
    }
    updated.add(block);
  }

  return changed ? updated : null;
}

MarkflowListBlock? _removeBlockInListBlock(
  MarkflowListBlock list,
  MarkflowBlockId id,
) {
  var changed = false;
  final updatedItems = <MarkflowListItemBlock>[];

  for (final item in list.items) {
    if (item.id == id) {
      changed = true;
      continue;
    }
    final childUpdated = _removeBlockInList(item.children, id);
    if (childUpdated != null) {
      updatedItems.add(item.copyWith(children: childUpdated));
      changed = true;
    } else {
      updatedItems.add(item);
    }
  }

  if (!changed) {
    return null;
  }
  if (updatedItems.isEmpty) {
    return null;
  }
  return list.copyWith(items: updatedItems);
}

List<MarkflowBlock>? _updateListItemsInBlocks(
  List<MarkflowBlock> blocks,
  MarkflowBlockId itemId,
  List<MarkflowListItemBlock>? Function(
    List<MarkflowListItemBlock> items,
    int index,
  ) update,
) {
  var changed = false;
  final updatedBlocks = <MarkflowBlock>[];

  for (final block in blocks) {
    if (block is MarkflowListBlock) {
      final index = block.items.indexWhere((item) => item.id == itemId);
      if (index != -1) {
        final updatedItems = update(block.items, index);
        if (updatedItems != null && updatedItems.isNotEmpty) {
          updatedBlocks.add(block.copyWith(items: updatedItems));
        }
        changed = true;
        continue;
      }

      var itemsChanged = false;
      final updatedItems = <MarkflowListItemBlock>[];
      for (final item in block.items) {
        final childUpdated = _updateListItemsInBlocks(
          item.children,
          itemId,
          update,
        );
        if (childUpdated != null) {
          updatedItems.add(item.copyWith(children: childUpdated));
          itemsChanged = true;
        } else {
          updatedItems.add(item);
        }
      }
      if (itemsChanged) {
        updatedBlocks.add(block.copyWith(items: updatedItems));
        changed = true;
        continue;
      }
    } else if (block is MarkflowBlockQuoteBlock) {
      final childUpdated = _updateListItemsInBlocks(
        block.children,
        itemId,
        update,
      );
      if (childUpdated != null) {
        updatedBlocks.add(
          MarkflowBlockQuoteBlock(id: block.id, children: childUpdated),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowCalloutBlock) {
      final childUpdated = _updateListItemsInBlocks(
        block.children,
        itemId,
        update,
      );
      if (childUpdated != null) {
        updatedBlocks.add(
          MarkflowCalloutBlock(
            id: block.id,
            variant: block.variant,
            title: block.title,
            children: childUpdated,
          ),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowListItemBlock) {
      final childUpdated = _updateListItemsInBlocks(
        block.children,
        itemId,
        update,
      );
      if (childUpdated != null) {
        updatedBlocks.add(block.copyWith(children: childUpdated));
        changed = true;
        continue;
      }
    }
    updatedBlocks.add(block);
  }

  return changed ? updatedBlocks : null;
}

MarkflowListItemBlock? _findListItemInBlocks(
  List<MarkflowBlock> blocks,
  MarkflowBlockId listItemId,
) {
  for (final block in blocks) {
    if (block is MarkflowListBlock) {
      for (final item in block.items) {
        if (item.id == listItemId) {
          return item;
        }
        final nested = _findListItemInBlocks(item.children, listItemId);
        if (nested != null) {
          return nested;
        }
      }
    } else if (block is MarkflowBlockQuoteBlock) {
      final nested = _findListItemInBlocks(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowCalloutBlock) {
      final nested = _findListItemInBlocks(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowListItemBlock) {
      final nested = _findListItemInBlocks(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

MarkflowListItemBlock? _findListItemContainingBlock(
  List<MarkflowBlock> blocks,
  MarkflowBlockId blockId,
) {
  for (final block in blocks) {
    if (block is MarkflowListBlock) {
      for (final item in block.items) {
        if (item.id == blockId) {
          return item;
        }
        if (_findBlockInList(item.children, blockId) != null) {
          return item;
        }
        final nested = _findListItemContainingBlock(item.children, blockId);
        if (nested != null) {
          return nested;
        }
      }
    } else if (block is MarkflowBlockQuoteBlock) {
      final nested = _findListItemContainingBlock(block.children, blockId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowCalloutBlock) {
      final nested = _findListItemContainingBlock(block.children, blockId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowListItemBlock) {
      if (_findBlockInList(block.children, blockId) != null) {
        return block;
      }
      final nested = _findListItemContainingBlock(block.children, blockId);
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

MarkflowListItemLocation? _findListItemLocation(
  List<MarkflowBlock> blocks,
  MarkflowBlockId listItemId, {
  required MarkflowListBlock? parentList,
  required MarkflowListItemBlock? parentListItem,
  required int? parentListIndex,
}) {
  for (final block in blocks) {
    if (block is MarkflowListBlock) {
      for (var i = 0; i < block.items.length; i++) {
        final item = block.items[i];
        if (item.id == listItemId) {
          return MarkflowListItemLocation(
            list: block,
            item: item,
            listIndex: i,
            parentList: parentList,
            parentListItem: parentListItem,
            parentListIndex: parentListIndex,
          );
        }
        final nested = _findListItemLocation(
          item.children,
          listItemId,
          parentList: block,
          parentListItem: item,
          parentListIndex: i,
        );
        if (nested != null) {
          return nested;
        }
      }
    } else if (block is MarkflowBlockQuoteBlock) {
      final nested = _findListItemLocation(
        block.children,
        listItemId,
        parentList: parentList,
        parentListItem: parentListItem,
        parentListIndex: parentListIndex,
      );
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowCalloutBlock) {
      final nested = _findListItemLocation(
        block.children,
        listItemId,
        parentList: parentList,
        parentListItem: parentListItem,
        parentListIndex: parentListIndex,
      );
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowListItemBlock) {
      final nested = _findListItemLocation(
        block.children,
        listItemId,
        parentList: parentList,
        parentListItem: parentListItem,
        parentListIndex: parentListIndex,
      );
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

MarkflowParentBlockQuote? _findParentBlockQuote(
  List<MarkflowBlock> blocks,
  MarkflowBlockId childId,
  MarkflowBlockQuoteBlock? currentQuote,
) {
  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    if (block.id == childId && currentQuote != null) {
      return MarkflowParentBlockQuote(
        blockQuote: currentQuote,
        childIndex: i,
      );
    }
    if (block is MarkflowBlockQuoteBlock) {
      final nested = _findParentBlockQuote(
        block.children,
        childId,
        block,
      );
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowCalloutBlock) {
      final nested = _findParentBlockQuote(
        block.children,
        childId,
        currentQuote,
      );
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowListBlock) {
      for (final item in block.items) {
        final nested = _findParentBlockQuote(
          item.children,
          childId,
          currentQuote,
        );
        if (nested != null) {
          return nested;
        }
      }
    } else if (block is MarkflowListItemBlock) {
      final nested = _findParentBlockQuote(
        block.children,
        childId,
        currentQuote,
      );
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

MarkflowListBlock? _findListByItemId(
  List<MarkflowBlock> blocks,
  MarkflowBlockId listItemId,
) {
  for (final block in blocks) {
    if (block is MarkflowListBlock) {
      if (block.items.any((item) => item.id == listItemId)) {
        return block;
      }
      for (final item in block.items) {
        final nested = _findListByItemId(item.children, listItemId);
        if (nested != null) {
          return nested;
        }
      }
    } else if (block is MarkflowBlockQuoteBlock) {
      final nested = _findListByItemId(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowCalloutBlock) {
      final nested = _findListByItemId(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowListItemBlock) {
      final nested = _findListByItemId(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

MarkflowBlockId? _findListIdByItemId(
  List<MarkflowBlock> blocks,
  MarkflowBlockId listItemId,
) {
  for (final block in blocks) {
    if (block is MarkflowListBlock) {
      if (block.items.any((item) => item.id == listItemId)) {
        return block.id;
      }
      for (final item in block.items) {
        final nested = _findListIdByItemId(item.children, listItemId);
        if (nested != null) {
          return nested;
        }
      }
    } else if (block is MarkflowBlockQuoteBlock) {
      final nested = _findListIdByItemId(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowCalloutBlock) {
      final nested = _findListIdByItemId(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    } else if (block is MarkflowListItemBlock) {
      final nested = _findListIdByItemId(block.children, listItemId);
      if (nested != null) {
        return nested;
      }
    }
  }
  return null;
}

MarkflowBlockId? _previousTextBlockIdInList(
  List<MarkflowBlock> blocks,
  MarkflowBlockId id,
) {
  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    if (block.id == id) {
      for (var j = i - 1; j >= 0; j--) {
        final candidateId = _lastTextBlockIdInBlock(blocks[j]);
        if (candidateId != null) {
          return candidateId;
        }
      }
      return null;
    }
    if (block is MarkflowBlockQuoteBlock) {
      final found = _previousTextBlockIdInList(block.children, id);
      if (found != null) {
        return found;
      }
    } else if (block is MarkflowCalloutBlock) {
      final found = _previousTextBlockIdInList(block.children, id);
      if (found != null) {
        return found;
      }
    } else if (block is MarkflowListBlock) {
      for (final item in block.items) {
        final found = _previousTextBlockIdInList(item.children, id);
        if (found != null) {
          return found;
        }
      }
    } else if (block is MarkflowListItemBlock) {
      final found = _previousTextBlockIdInList(block.children, id);
      if (found != null) {
        return found;
      }
    }
  }
  return null;
}

MarkflowBlockId? _nextTextBlockIdInList(
  List<MarkflowBlock> blocks,
  MarkflowBlockId id,
) {
  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    if (block.id == id) {
      for (var j = i + 1; j < blocks.length; j++) {
        final candidateId = _firstTextBlockIdInBlock(blocks[j]);
        if (candidateId != null) {
          return candidateId;
        }
      }
      return null;
    }
    if (block is MarkflowBlockQuoteBlock) {
      final found = _nextTextBlockIdInList(block.children, id);
      if (found != null) {
        return found;
      }
    } else if (block is MarkflowCalloutBlock) {
      final found = _nextTextBlockIdInList(block.children, id);
      if (found != null) {
        return found;
      }
    } else if (block is MarkflowListBlock) {
      for (final item in block.items) {
        final found = _nextTextBlockIdInList(item.children, id);
        if (found != null) {
          return found;
        }
      }
    } else if (block is MarkflowListItemBlock) {
      final found = _nextTextBlockIdInList(block.children, id);
      if (found != null) {
        return found;
      }
    }
  }
  return null;
}

MarkflowBlockId? _firstTextBlockIdInBlock(MarkflowBlock block) {
  if (block is MarkflowTextBlock) {
    return block.id;
  }
  if (block is MarkflowBlockQuoteBlock) {
    for (final child in block.children) {
      final candidate = _firstTextBlockIdInBlock(child);
      if (candidate != null) {
        return candidate;
      }
    }
  } else if (block is MarkflowCalloutBlock) {
    for (final child in block.children) {
      final candidate = _firstTextBlockIdInBlock(child);
      if (candidate != null) {
        return candidate;
      }
    }
  } else if (block is MarkflowListBlock) {
    for (final item in block.items) {
      for (final child in item.children) {
        final candidate = _firstTextBlockIdInBlock(child);
        if (candidate != null) {
          return candidate;
        }
      }
    }
  } else if (block is MarkflowListItemBlock) {
    for (final child in block.children) {
      final candidate = _firstTextBlockIdInBlock(child);
      if (candidate != null) {
        return candidate;
      }
    }
  }
  return null;
}

MarkflowBlockId? _lastTextBlockIdInBlock(MarkflowBlock block) {
  if (block is MarkflowTextBlock) {
    return block.id;
  }
  if (block is MarkflowBlockQuoteBlock) {
    for (final child in block.children.reversed) {
      final candidate = _lastTextBlockIdInBlock(child);
      if (candidate != null) {
        return candidate;
      }
    }
  } else if (block is MarkflowCalloutBlock) {
    for (final child in block.children.reversed) {
      final candidate = _lastTextBlockIdInBlock(child);
      if (candidate != null) {
        return candidate;
      }
    }
  } else if (block is MarkflowListBlock) {
    for (final item in block.items.reversed) {
      for (final child in item.children.reversed) {
        final candidate = _lastTextBlockIdInBlock(child);
        if (candidate != null) {
          return candidate;
        }
      }
    }
  } else if (block is MarkflowListItemBlock) {
    for (final child in block.children.reversed) {
      final candidate = _lastTextBlockIdInBlock(child);
      if (candidate != null) {
        return candidate;
      }
    }
  }
  return null;
}

List<MarkflowBlock>? _mergeAdjacentInList(
  List<MarkflowBlock> blocks,
  MarkflowBlockId firstId,
  MarkflowBlockId secondId,
) {
  var changed = false;
  final updated = <MarkflowBlock>[];

  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    if (i < blocks.length - 1 &&
        block.id == firstId &&
        blocks[i + 1].id == secondId &&
        block is MarkflowTextBlock &&
        blocks[i + 1] is MarkflowTextBlock) {
      final next = blocks[i + 1] as MarkflowTextBlock;
      if (block.runtimeType == next.runtimeType) {
        final mergedText = block.plainText + next.plainText;
        updated.add(
          block.copyWith(
            inline: inlineFromPlainText(mergedText),
          ),
        );
        i += 1;
        changed = true;
        continue;
      }
    }

    if (block is MarkflowBlockQuoteBlock) {
      final childUpdated = _mergeAdjacentInList(
        block.children,
        firstId,
        secondId,
      );
      if (childUpdated != null) {
        updated.add(
          MarkflowBlockQuoteBlock(id: block.id, children: childUpdated),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowCalloutBlock) {
      final childUpdated = _mergeAdjacentInList(
        block.children,
        firstId,
        secondId,
      );
      if (childUpdated != null) {
        updated.add(
          MarkflowCalloutBlock(
            id: block.id,
            variant: block.variant,
            title: block.title,
            children: childUpdated,
          ),
        );
        changed = true;
        continue;
      }
    } else if (block is MarkflowListBlock) {
      final listUpdated = _mergeAdjacentInListBlock(
        block,
        firstId,
        secondId,
      );
      if (listUpdated != null) {
        updated.add(listUpdated);
        changed = true;
        continue;
      }
    } else if (block is MarkflowListItemBlock) {
      final childUpdated = _mergeAdjacentInList(
        block.children,
        firstId,
        secondId,
      );
      if (childUpdated != null) {
        updated.add(block.copyWith(children: childUpdated));
        changed = true;
        continue;
      }
    }

    updated.add(block);
  }

  return changed ? updated : null;
}

MarkflowListBlock? _mergeAdjacentInListBlock(
  MarkflowListBlock list,
  MarkflowBlockId firstId,
  MarkflowBlockId secondId,
) {
  var changed = false;
  final updatedItems = <MarkflowListItemBlock>[];

  for (final item in list.items) {
    final childUpdated = _mergeAdjacentInList(
      item.children,
      firstId,
      secondId,
    );
    if (childUpdated != null) {
      updatedItems.add(item.copyWith(children: childUpdated));
      changed = true;
    } else {
      updatedItems.add(item);
    }
  }

  return changed ? list.copyWith(items: updatedItems) : null;
}

int _nextIdStart(List<MarkflowBlock> blocks) {
  var maxId = 0;
  void visitBlocks(List<MarkflowBlock> blocks) {
    for (final block in blocks) {
      final value = block.id.value;
      if (value.startsWith('b')) {
        final parsed = int.tryParse(value.substring(1));
        if (parsed != null && parsed > maxId) {
          maxId = parsed;
        }
      }
      if (block is MarkflowBlockQuoteBlock) {
        visitBlocks(block.children);
      } else if (block is MarkflowCalloutBlock) {
        visitBlocks(block.children);
      } else if (block is MarkflowListBlock) {
        for (final item in block.items) {
          visitBlocks(item.children);
        }
      } else if (block is MarkflowListItemBlock) {
        visitBlocks(block.children);
      }
    }
  }

  visitBlocks(blocks);
  return maxId + 1;
}
