# Milestone 0 Decisions (markflow)

This document captures Milestone 0 scope decisions for markflow and acts as
the baseline for API shape and Markdown behavior.

## Markdown dialect
- Use package:markdown defaults (Document with extensionSet unset and default
  block/inline syntaxes enabled, which adds ExtensionSet.commonMark).
- This implies CommonMark core plus fenced code blocks and inline HTML.
- No GitHub-flavored extensions by default (tables, task lists, strikethrough,
  autolink extensions, footnotes, header IDs, alerts, emoji, color swatches).

## Public API surface
- MarkflowController owns the document model, selection, command dispatch,
  and undo/redo.
- MarkflowEditor is the Flutter widget that renders and edits a controller.
- MarkflowThemeData provides typography/spacing styles and block render hooks.

## Pure data APIs
- importMarkdown(String markdown): replace the document from Markdown using
  package:markdown parsing.
- exportMarkdown(): return a deterministic Markdown serialization.

## Markdown normalization (export)
- Normalize line endings to "\n" and emit a trailing newline for non-empty
  documents.
- Unordered list marker is "-" and ordered lists use "1." for all items.
- Code blocks serialize as fenced blocks with triple backticks; info string
  preserved when present.
- Do not preserve input whitespace or list marker variants except where needed
  inside code blocks.

## Supported vs intentionally unsupported
- Supported: CommonMark blocks/inlines provided by package:markdown defaults.
- Unsupported until revisited: all GitHub-flavored extensions and any
  non-default package:markdown extensions.
