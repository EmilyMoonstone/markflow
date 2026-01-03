# markflow

A block-based Markdown editor for Flutter with paragraph-level live preview.

**markflow** keeps the active paragraph as raw Markdown while rendering the rest of
the document, so you can type with precision and read without distraction. It is
built for mobile, desktop, and web, with a configurable toolbar, theming hooks,
custom blocks, and safe Markdown round-trips.

## Features

- Paragraph-level live preview (active paragraph stays editable Markdown).
- Floating or docked toolbar with keyboard shortcuts.
- Full Markdown round-trip (CommonMark + GFM options).
- Block types: headings, lists, blockquotes, code blocks, callouts, thematic breaks.
- Inline formatting: bold, italic, strikethrough, code, links, images.
- Mentions overlay, image insertion hooks, and custom renderers.
- Undo/redo with a bounded history stack.

## Getting started

Add the dependency:

```yaml
dependencies:
  markflow: ^0.1.0
```

## Usage

```dart
import 'package:flutter/material.dart';
import 'package:markflow/markflow.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  late final MarkflowController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MarkflowController.fromMarkdown(
      '# Notes\n\nWrite in Markdown. Preview everywhere else.',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MarkflowEditor(
      controller: _controller,
      toolbarDock: MarkflowToolbarDock.top,
      toolbarVisibility: MarkflowToolbarVisibility.always,
      mentionSuggestions: (request) async => const [
        MarkflowMentionSuggestion(id: '1', label: 'alice'),
      ],
      onImageInsert: (request) async => const MarkflowImagePayload(
        destination: 'https://placehold.co/240x120/png',
        altText: 'Example',
      ),
      theme: MarkflowThemeData(
        codeHighlighter: (code, language, base) {
          return TextSpan(text: code, style: base);
        },
      ),
    );
  }
}
```

## Configuration

### Markdown dialect

```dart
final controller = MarkflowController(
  markdownConfig: const MarkflowMarkdownConfig(
    dialect: MarkflowMarkdownDialect.commonMark,
  ),
);
```

### Custom blocks

```dart
controller.insertCustomBlockAfter(
  controller.document.blocks.first.id,
  markdown: ':::note\nCustom body\n:::',
  debugLabel: 'note',
);
```

### Callouts

Callouts use blockquote syntax with a label:

```
> [!INFO] Title
> Body
```

Variants: `info`, `warning`, `tip`, `note`.

## Example

See the `example/` app for a full demo of mentions, images, callouts, and
toolbar actions.

## Notes

- The JSON persistence codec is intentionally internal (`lib/src`).
- Markdown output is normalized for stable round-trips.

## License

MIT
