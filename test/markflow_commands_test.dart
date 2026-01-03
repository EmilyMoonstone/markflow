import 'package:flutter_test/flutter_test.dart';

import 'package:markflow/markflow.dart';

void main() {
  test('indent and outdent list items', () {
    final generator = MarkflowBlockIdGenerator();
    final first = MarkflowListItemBlock(
      id: generator.nextId(),
      children: [
        MarkflowParagraphBlock(
          id: generator.nextId(),
          inline: const [MarkflowInlineText('First')],
        ),
      ],
    );
    final second = MarkflowListItemBlock(
      id: generator.nextId(),
      children: [
        MarkflowParagraphBlock(
          id: generator.nextId(),
          inline: const [MarkflowInlineText('Second')],
        ),
      ],
    );
    final list = MarkflowListBlock(
      id: generator.nextId(),
      ordered: false,
      items: [first, second],
    );
    final document = MarkflowDocument.fromBlocks(
      [list],
      idGenerator: generator,
    );

    IndentListItemCommand(listItemId: second.id).apply(document);

    final updated = document.blocks.first as MarkflowListBlock;
    final updatedFirst = updated.items.first;
    final nestedList = updatedFirst.children.last as MarkflowListBlock;
    expect(nestedList.items.length, 1);
    expect(nestedList.items.first.id, second.id);

    OutdentListItemCommand(listItemId: second.id).apply(document);

    final restored = document.blocks.first as MarkflowListBlock;
    expect(restored.items.length, 2);
    expect(restored.items[1].id, second.id);
  });

  test('insert custom block command normalizes markdown', () {
    final generator = MarkflowBlockIdGenerator();
    final paragraph = MarkflowParagraphBlock(
      id: generator.nextId(),
      inline: const [MarkflowInlineText('Hello')],
    );
    final document = MarkflowDocument.fromBlocks(
      [paragraph],
      idGenerator: generator,
    );

    InsertCustomBlockCommand(
      afterBlockId: paragraph.id,
      markdown: 'Note',
      debugLabel: 'note',
    ).apply(document);

    expect(document.blocks.length, 2);
    final custom = document.blocks[1] as MarkflowCustomBlock;
    expect(custom.markdown, 'Note\n');
    expect(custom.debugLabel, 'note');
  });
}
