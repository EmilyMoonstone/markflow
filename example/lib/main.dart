import 'package:flutter/material.dart';
import 'package:markflow/markflow.dart';

void main() {
  runApp(const MarkflowExampleApp());
}

class MarkflowExampleApp extends StatelessWidget {
  const MarkflowExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'markflow demo',
      theme: ThemeData.light(useMaterial3: true),
      home: const MarkflowExampleScreen(),
    );
  }
}

class MarkflowExampleScreen extends StatefulWidget {
  const MarkflowExampleScreen({super.key});

  @override
  State<MarkflowExampleScreen> createState() => _MarkflowExampleScreenState();
}

class _MarkflowExampleScreenState extends State<MarkflowExampleScreen> {
  late final MarkflowController _controller;

  final List<MarkflowMentionSuggestion> _people = const [
    MarkflowMentionSuggestion(id: '1', label: 'alice', subtitle: 'Design'),
    MarkflowMentionSuggestion(id: '2', label: 'ben', subtitle: 'Engineering'),
    MarkflowMentionSuggestion(id: '3', label: 'carla', subtitle: 'Product'),
  ];

  @override
  void initState() {
    super.initState();
    _controller = MarkflowController.fromMarkdown(_seedMarkdown);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('markflow demo'),
        actions: [
          IconButton(
            tooltip: 'Export Markdown',
            icon: const Icon(Icons.share),
            onPressed: () {
              final markdown = _controller.exportMarkdown();
              showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Markdown'),
                  content: SingleChildScrollView(
                    child: Text(markdown),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: MarkflowEditor(
        controller: _controller,
        toolbarDock: MarkflowToolbarDock.top,
        toolbarVisibility: MarkflowToolbarVisibility.always,
        mentionSuggestions: _suggestMentions,
        onMentionTap: (mention) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Mentioned ${mention.label}')),
          );
        },
        onImageInsert: (request) async {
          return const MarkflowImagePayload(
            destination: 'https://placehold.co/240x120/png',
            altText: 'Placeholder',
            title: 'Example image',
          );
        },
        theme: MarkflowThemeData(
          imageBuilder: (context, image) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                image.destination,
                width: 240,
                height: 120,
                fit: BoxFit.cover,
              ),
            );
          },
          calloutTheme: MarkflowCalloutThemeData(
            styles: {
              MarkflowCalloutVariant.info: const MarkflowCalloutStyle(
                backgroundColor: Color(0xFFE7F5FF),
                borderColor: Color(0xFF339AF0),
              ),
              MarkflowCalloutVariant.warning: const MarkflowCalloutStyle(
                backgroundColor: Color(0xFFFFF4E6),
                borderColor: Color(0xFFF08C00),
              ),
              MarkflowCalloutVariant.tip: const MarkflowCalloutStyle(
                backgroundColor: Color(0xFFE6FCF5),
                borderColor: Color(0xFF12B886),
              ),
              MarkflowCalloutVariant.note: const MarkflowCalloutStyle(
                backgroundColor: Color(0xFFF8F9FA),
                borderColor: Color(0xFF868E96),
              ),
            },
          ),
        ),
      ),
    );
  }

  Future<List<MarkflowMentionSuggestion>> _suggestMentions(
    MarkflowMentionRequest request,
  ) async {
    if (request.query.isEmpty) {
      return _people;
    }
    final query = request.query.toLowerCase();
    return _people
        .where((person) => person.label.toLowerCase().contains(query))
        .toList();
  }
}

const String _seedMarkdown = '''# markflow demo

Write Markdown in the active paragraph. Everything else renders live.

- Use **bold**, *italic*, ~~strikethrough~~, and `inline code`.
- Convert lists with the toolbar and indent with Tab / Shift+Tab.

> [!INFO] Live preview
> This is a callout block rendered from Markdown.

Here is an image: ![Sample](https://placehold.co/240x120/png "Example")

Mention someone with @alice, @ben, or @carla.
''';
