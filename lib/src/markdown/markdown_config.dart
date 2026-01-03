/// Markdown dialect configuration and extension selection.
import 'package:markdown/markdown.dart' as md;

/// Supported Markdown dialects for parsing.
enum MarkflowMarkdownDialect {
  commonMark,
  gfm,
}

/// Configuration for Markdown parsing.
class MarkflowMarkdownConfig {
  const MarkflowMarkdownConfig({
    this.dialect = MarkflowMarkdownDialect.gfm,
    this.extensionSet,
    this.incrementalParsing = false,
  });

  /// Selected dialect when [extensionSet] is not provided.
  final MarkflowMarkdownDialect dialect;

  /// Override extension set for the markdown parser.
  final md.ExtensionSet? extensionSet;

  /// Enable incremental parsing helpers in the parser.
  final bool incrementalParsing;

  /// Resolve the effective extension set.
  md.ExtensionSet get resolvedExtensionSet {
    return extensionSet ??
        (dialect == MarkflowMarkdownDialect.commonMark
            ? md.ExtensionSet.commonMark
            : md.ExtensionSet.gitHubWeb);
  }
}
