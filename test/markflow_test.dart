import 'package:flutter_test/flutter_test.dart';

import 'package:markflow/markflow.dart';
import 'package:markflow/src/markdown/markdown_parser.dart';
import 'package:markflow/src/markdown/markdown_serializer.dart';

void main() {
  test('imports and exports basic markdown', () {
    const markdown = 'Hello world';
    final controller = MarkflowController.fromMarkdown(markdown);
    expect(controller.exportMarkdown(), 'Hello world\n');
  });

  test('round-trips core markdown blocks', () {
    const markdown = '''# Title

Paragraph with **bold**, *em*, `code`, and [link](https://example.com "Site").

> Quote line

- Item one
- Item two

1. Ordered one
2. Ordered two

```dart
void main() {}
```
''';

    const expected = '''# Title

Paragraph with **bold**, *em*, `code`, and [link](https://example.com "Site").

> Quote line

- Item one
- Item two

1. Ordered one
1. Ordered two

```dart
void main() {}
```
''';

    final document = parseMarkdownToDocument(markdown);
    expect(serializeDocumentToMarkdown(document), expected);
  });

  test('round-trips nested lists and blockquotes', () {
    const markdown = '- Parent\n'
        '  - Child one\n'
        '  - Child two\n'
        '\n'
        '> First line\n'
        '>\n'
        '> Second line\n';

    const expected = '- Parent\n'
        '  \n'
        '  - Child one\n'
        '  - Child two\n'
        '\n'
        '> First line\n'
        '>\n'
        '> Second line\n';

    final document = parseMarkdownToDocument(markdown);
    expect(serializeDocumentToMarkdown(document), expected);
  });

  test('round-trips inline code with backticks and hard breaks', () {
    const markdown = 'Inline ``tick`here`` and `plain`. Line break here.  \n'
        'Next line.\n';

    final document = parseMarkdownToDocument(markdown);
    expect(serializeDocumentToMarkdown(document), markdown);
  });

  test('round-trips blockquotes with lists', () {
    const markdown = '> - Alpha\n> - Beta\n';
    final document = parseMarkdownToDocument(markdown);
    expect(serializeDocumentToMarkdown(document), markdown);
  });

  test('round-trips links and images with quoted titles', () {
    const markdown =
        'Image ![Alt](https://example.com/image.png "A \\\"quote\\\"") '
        'and [link](https://example.com "Title").\n';
    const expected =
        'Image ![Alt](https://example.com/image.png "A &quot;quote&quot;") '
        'and [link](https://example.com "Title").\n';
    final document = parseMarkdownToDocument(markdown);
    expect(serializeDocumentToMarkdown(document), expected);
  });

  test('round-trips loose ordered lists', () {
    const markdown = '1. First\n\n2. Second\n';
    const expected = '1. First\n\n1. Second\n';
    final document = parseMarkdownToDocument(markdown);
    expect(serializeDocumentToMarkdown(document), expected);
  });

  test('round-trips nested blockquotes with paragraphs', () {
    const markdown = '> Outer\n>\n> > Inner line\n';
    final document = parseMarkdownToDocument(markdown);
    expect(serializeDocumentToMarkdown(document), markdown);
  });

  test('serializes custom blocks with markdown payload', () {
    final generator = MarkflowBlockIdGenerator();
    final blocks = [
      MarkflowParagraphBlock(
        id: generator.nextId(),
        inline: const [MarkflowInlineText('Intro')],
      ),
      MarkflowCustomBlock(
        id: generator.nextId(),
        markdown: ':::note\nCustom body\n:::',
        debugLabel: 'note',
      ),
      MarkflowParagraphBlock(
        id: generator.nextId(),
        inline: const [MarkflowInlineText('After')],
      ),
    ];
    final document = MarkflowDocument.fromBlocks(
      blocks,
      idGenerator: generator,
    );
    const expected = 'Intro\n\n:::note\nCustom body\n:::\n\nAfter\n';
    expect(serializeDocumentToMarkdown(document), expected);
  });
}
