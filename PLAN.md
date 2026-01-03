# markflow milestones and task checklist

This plan assumes:
- Markdown is the canonical IO format.
- The editor exposes pure data APIs only (no storage plugins).
- Parsing uses package:markdown.
- All features must round-trip with Markdown.

## Milestone 0: Scope and API lock
- [ ] Confirm supported Markdown dialect (CommonMark + selected GFM features).
- [ ] Define public API surface (`MarkflowEditor`, `MarkflowController`, theming).
- [ ] Decide exact pure data APIs (e.g., `importMarkdown`, `exportMarkdown`).
- [ ] Define behavior for Markdown normalization (whitespace, list markers).
- [ ] Document supported and intentionally unsupported Markdown features.

## Milestone 1: Internal document model (lossless)
- [ ] Design block and inline node types aligned to Markdown constructs.
- [ ] Add stable block IDs and ordering for toolbar anchoring and editing.
- [ ] Define selection model across blocks and inline ranges.
- [ ] Implement command interface for edits (insert/delete/split/merge).
- [ ] Implement undo/redo with bounded history.
- [ ] Define model to JSON for debugging and tests (not public storage API).

## Milestone 2: Parse and export pipeline (package:markdown)
- [ ] Build Markdown parser adapter to AST via package:markdown.
- [ ] Map AST nodes to internal block/inline model.
- [ ] Handle lists, blockquotes, code blocks, and links in mapping.
- [ ] Implement deterministic Markdown serializer from model.
- [ ] Add round-trip tests for sample documents and edge cases.

## Milestone 3: Core editor and live preview
- [ ] Implement active-paragraph text editor with plain Markdown input.
- [ ] Render inactive blocks using Markdown-to-TextSpan rendering.
- [ ] Keep edits local to the active block; re-render neighbors when needed.
- [ ] Implement list continuation, split/merge, and backspace behavior.
- [ ] Add multi-line selection and block conversion actions.
- [ ] Ensure predictable caret behavior and focus handling.

## Milestone 4: Toolbar and command UX
- [ ] Implement floating toolbar anchored to active paragraph.
- [ ] Wire toolbar actions to command dispatcher.
- [ ] Add keyboard shortcuts for desktop/web.
- [ ] Ensure commands produce Markdown-compatible output only.
- [ ] Add tooltips and basic accessibility semantics.

## Milestone 5: Theming and customization (Markdown compatible)
- [ ] Define theme system for typography, spacing, and block visuals.
- [ ] Allow custom renderers for blocks and inline marks.
- [ ] Ensure custom blocks have a Markdown representation.
- [ ] Add hooks for mention-like overlays if needed, Markdown-safe only.

## Milestone 6: Quality, examples, and docs
- [ ] Unit tests for commands and round-trip parse/export.
- [ ] Widget tests for live preview, toolbar, and selection behavior.
- [ ] Example app showing core features and theme customization.
- [ ] README updates documenting pure data APIs and Markdown guarantees.
- [ ] Publish checklist (pubspec, changelog, versioning).
