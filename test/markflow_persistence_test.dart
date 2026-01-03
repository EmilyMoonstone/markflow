import 'package:flutter_test/flutter_test.dart';

import 'package:markflow/markflow.dart';
import 'package:markflow/src/markflow_persistence.dart';

void main() {
  test('persistence round-trip preserves document model', () {
    final generator = MarkflowBlockIdGenerator();
    final blocks = [
      MarkflowHeadingBlock(
        id: generator.nextId(),
        level: 2,
        inline: const [MarkflowInlineText('Title')],
      ),
      MarkflowCalloutBlock(
        id: generator.nextId(),
        variant: MarkflowCalloutVariant.info,
        title: 'Heads up',
        children: [
          MarkflowParagraphBlock(
            id: generator.nextId(),
            inline: const [MarkflowInlineText('Details')],
          ),
        ],
      ),
      MarkflowListBlock(
        id: generator.nextId(),
        ordered: false,
        items: [
          MarkflowListItemBlock(
            id: generator.nextId(),
            taskState: MarkflowTaskState.unchecked,
            children: [
              MarkflowParagraphBlock(
                id: generator.nextId(),
                inline: const [MarkflowInlineText('Task')],
              ),
            ],
          ),
        ],
      ),
      MarkflowCodeBlock(
        id: generator.nextId(),
        code: 'final answer = 42;\n',
        info: 'dart',
      ),
    ];

    final document = MarkflowDocument.fromBlocks(
      blocks,
      idGenerator: generator,
    );

    final encoded = MarkflowPersistenceCodec.encode(document);
    final decoded = MarkflowPersistenceCodec.decode(encoded);

    expect(decoded.toDebugJson(), document.toDebugJson());
  });
}
