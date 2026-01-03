import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:markflow/markflow.dart';

void main() {
  testWidgets('renders toolbar and active paragraph', (tester) async {
    final controller = MarkflowController.fromMarkdown('First\n\nSecond');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkflowEditor(
            controller: controller,
            toolbarDock: MarkflowToolbarDock.top,
            toolbarVisibility: MarkflowToolbarVisibility.always,
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Icons.format_bold), findsOneWidget);
    final secondParagraph = find.byWidgetPredicate(
      (widget) =>
          widget is RichText && widget.text.toPlainText().contains('Second'),
    );
    expect(secondParagraph, findsWidgets);
  });

  testWidgets('preview-only mode renders without TextField', (tester) async {
    final controller = MarkflowController.fromMarkdown('Preview\n\nOnly');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkflowEditor(
            controller: controller,
            previewOnly: true,
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsNothing);
  });
}
