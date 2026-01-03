# markflow milestones and task checklist

This plan assumes:
- Markdown is the canonical IO format.
- The editor exposes pure data APIs only (no storage plugins).
- Parsing uses package:markdown.
- All features must round-trip with Markdown.

## Milestone 0: Scope and API lock
Decisions captured in `MILESTONE_0_DECISIONS.md`.
- [x] Confirm supported Markdown dialect (CommonMark + selected GFM features).
- [x] Define public API surface (`MarkflowEditor`, `MarkflowController`, theming).
- [x] Decide exact pure data APIs (e.g., `importMarkdown`, `exportMarkdown`).
- [x] Define behavior for Markdown normalization (whitespace, list markers).
- [x] Document supported and intentionally unsupported Markdown features.

## Milestone 1: Internal document model (lossless)
- [x] Design block and inline node types aligned to Markdown constructs.
- [x] Add stable block IDs and ordering for toolbar anchoring and editing.
- [x] Define selection model across blocks and inline ranges.
- [x] Implement command interface for edits (insert/delete/split/merge).
- [x] Implement undo/redo with bounded history.
- [x] Define model to JSON for debugging and tests (not public storage API).

## Milestone 2: Parse and export pipeline (package:markdown)
- [x] Build Markdown parser adapter to AST via package:markdown.
- [x] Map AST nodes to internal block/inline model.
- [x] Handle lists, blockquotes, code blocks, and links in mapping.
- [x] Implement deterministic Markdown serializer from model.
- [x] Add round-trip tests for sample documents and edge cases.

## Milestone 3: Core editor and live preview
- [x] Implement active-paragraph text editor with plain Markdown input.
- [x] Render inactive blocks using Markdown-to-TextSpan rendering.
- [x] Keep edits local to the active block; re-render neighbors when needed.
- [x] Implement list continuation, split/merge, and backspace behavior.
- [x] Add multi-line selection and block conversion actions.
- [x] Ensure predictable caret behavior and focus handling.

## Milestone 4: Toolbar and command UX
- [x] Implement floating toolbar anchored to active paragraph.
- [x] Wire toolbar actions to command dispatcher.
- [x] Add keyboard shortcuts for desktop/web.
- [x] Ensure commands produce Markdown-compatible output only.
- [x] Add tooltips and basic accessibility semantics.

## Milestone 5: Theming and customization (Markdown compatible)
- [x] Define theme system for typography, spacing, and block visuals.
- [x] Allow custom renderers for blocks and inline marks.
- [x] Ensure custom blocks have a Markdown representation.
- [x] Add hooks for mention-like overlays if needed, Markdown-safe only.

## Milestone 6: DESCRIPTION.md parity gaps

### 6.1 Editor UX + commands
- [x] Toolbar display modes (show always/selection/hover) and docking (top/bottom/bubble).
- [x] Formatting commands: strikethrough, link insertion, blockquote, code block, horizontal rule.
- [x] List commands: toggle unordered/ordered/task lists and list conversion for selections.
- [x] Multi-line selection model in editor UI + block conversion actions.
- [x] Read-only mode and preview-only mode in editor widget.
- [x] Smart paste (auto-link, list normalization) and auto-pair helpers.
- [x] Indent/outdent list items via Tab/Shift+Tab (desktop/web).

### 6.2 Mentions + media
- [x] Mentions overlay UI with tap/hover action callbacks and custom triggers.
- [x] Image insertion flow and custom image resolver hooks.
- [x] Callout block syntax parsing + variant theming (info/warning/tip/note).

### 6.3 Parsing/serialization + performance
- [x] Syntax highlighting option for fenced code blocks.
- [x] Configurable Markdown dialect toggles (CommonMark vs GFM options).
- [x] Custom block insertion API with Markdown-safe serialization.
- [x] Stable JSON persistence API (non-public) for schema evolution.
- [x] Performance: lazy list rendering and incremental block parsing.

## Milestone 7: Quality, examples, and docs
- [x] Make sure the editor behave if like the text would be in one input field. Navigation with arrow keys between blocks. Selecting text over more then one block.
- [x] Unit tests for commands and round-trip parse/export.
- [x] Widget tests for live preview, toolbar, and selection behavior.
- [x] Example app showing core features and theme customization.
- [x] README updates documenting pure data APIs and Markdown guarantees.
- [x] Documentate every file under lib/.
- [x] Create a professional, detailled and good looking README.md pub.dev
- [x] Publish checklist (pubspec, changelog, versioning).
