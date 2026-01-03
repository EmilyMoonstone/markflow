## markflow — a block-based Markdown editor with paragraph-level live preview for Flutter

**markflow** is a product-grade, highly customizable Markdown editor for Flutter that feels like a modern note app: fast typing, rich formatting, and a preview that stays out of your way. Its signature experience is **paragraph-level live preview**: the paragraph your caret is currently in stays as editable plain text (with Markdown syntax visible), while **all other paragraphs render instantly**—so you get readability *and* precision at the same time.

To keep your hands on the keyboard and your eyes on the content, markflow also supports a **contextual floating toolbar** that **hovers above the current paragraph** (the one your cursor is in). It follows your focus as you move through the document, so formatting tools are always right where you’re working—without permanently occupying screen space.

Designed for **mobile, desktop, and web**, markflow is built around a block/paragraph document model where each paragraph can be its own widget for performance, composability, and fine-grained styling.

---

## Why markflow feels different

Most editors force you to choose between “raw Markdown” and “full WYSIWYG.” markflow sits in the sweet spot:

* **Write Markdown when you want** (current paragraph shows syntax).
* **Read formatted content everywhere else** (non-active paragraphs render).
* **Format instantly without hunting UI** (toolbar floats over the active paragraph).
* **Keep your cursor predictable** (no fighting the renderer while typing).
* **Scale to long documents** (block widgets + lazy rendering strategies).

---

## Core features

### Paragraph-level live preview (the headline feature)

* Only the **active paragraph** is editable plain text with Markdown syntax.
* All **inactive paragraphs** render as rich Markdown.
* Ideal for long-form notes, documentation, changelogs, and knowledge bases.

### Floating paragraph toolbar (context-aware)

* A **lightweight toolbar that hovers over the current paragraph**.
* Follows caret focus as you navigate between blocks.
* Great for touch + mouse workflows (mobile/tablet/desktop).
* Can be configured to:

  * show always / show on selection / show on hover (desktop/web)
  * dock to top/bottom, or behave as a bubble menu
  * render your own custom buttons/actions

### Formatting & Markdown coverage (built-in)

Quick actions to toggle or apply common Markdown constructs:

* **Inline:** Bold, Italic, Strikethrough, Inline Code, Links
* **Blocks:** Headings (H1–H6), Quote & Blockquote, Code Block, Horizontal Rule
* **Lists:** Unordered list, Checkbox / task list (multi-line conversion supported)
* **Media:** Images (custom resolvers supported)
* **Callouts:** Info/Warning/Tip/Note-style blocks (customizable variants)

### Mentions (powerful + extensible)

* Trigger suggestions with **“@” by default** (e.g. `@entity`)
* Support **custom triggers** like `#`, `!`, or any char/string
* Provide suggestions from your own data source
* Handle interaction with callbacks:

  * `onMentionTap(mention)`
  * `onMentionHover(mention)` (desktop/web)
  * or a unified `onMentionAction(mention, actionType)`

### Custom styled blocks (your app’s content, your look)

* Define custom block types and renderers (e.g. “Decision”, “Definition”, “Spoiler”, “FAQ”, …)
* Inject custom style rules per block/inline mark
* Theme everything: typography, spacing, list markers, quote bars, callout palettes, etc.

### Multi-line selection & conversion

* Select multiple lines/paragraphs and convert them in one go:

  * Turn lines into lists / task lists
  * Apply or remove heading levels
  * Wrap selections in blockquotes or code blocks
  * Normalize indentation and list markers

### Highly customizable widget

Built to be embedded in real apps:

* Configurable toolbars (button order, groups, icons, custom actions)
* Keyboard shortcuts and command palette hooks (desktop/web)
* Custom parsing/rendering policies (e.g. restrict certain Markdown)
* Pluggable overlays (mentions, link editor, image picker, etc.)
* Read-only mode and “preview-only” mode

---

## Extra features that make it production-ready (recommended)

### Editing experience

* **Undo / redo** with a bounded history stack
* **Smart paste** (auto-convert pasted URLs to links, normalize lists)
* **Auto continuation** for lists and task lists on Enter
* **Indent / outdent** list items via Tab / Shift+Tab (desktop/web)
* **Auto-pair** for `**`, `_`, `` ` ``, `[]()`, etc. (optional)

### Document IO

* **Import Markdown → document model**
* **Export document model → Markdown**
* Stable serialization for persistence (e.g. JSON) to support future schema changes

### Rendering & theming

* **Syntax highlighting** for fenced code blocks (optional)
* Configurable Markdown dialect (CommonMark / GFM-style toggles)
* Custom image handling (network, file, assets, placeholders)

### Accessibility & platform polish

* Full **Semantics** labels for screen readers
* Predictable focus/selection behavior with hardware keyboards
* Hover tooltips for toolbar buttons on desktop/web

### Performance & scale

* Lazy list rendering for very long docs (virtualized blocks)
* Incremental parsing per block instead of whole-document parsing
* Optional “debounced render” on low-end devices

---

## Minimal usage (example API shape)

```dart
final controller = MarkflowController(
  initialMarkdown: '# Hello\n\nThis is **markflow**.\n\n@alice check this out.',
);

MarkflowEditor(
  controller: controller,
  toolbar: MarkflowToolbar.floatingOverParagraph(
    // optionally: showOnSelection / showOnHover / docked, etc.
  ),
  mentions: [
    MentionTrigger.at(
      suggestions: (query) => mySearchPeople(query),
      onTap: (mention) => openProfile(mention.id),
      onHover: (mention) => showHoverCard(mention),
    ),
    MentionTrigger.custom(
      trigger: '#',
      suggestions: (query) => mySearchTags(query),
      onTap: (mention) => filterByTag(mention.value),
    ),
  ],
  blocks: MarkflowBlockTheme(
    callouts: CalloutTheme.defaultVariants(),
    customBlocks: {
      'decision': (context, block) => DecisionBlockWidget(block: block),
    },
  ),
);
```