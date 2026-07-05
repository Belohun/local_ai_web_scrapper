// Verifies that the agent's decisions are turned into a valid, interactive
// genui surface.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:local_ai_web_scrapper/models/agent_models.dart';
import 'package:local_ai_web_scrapper/services/genui_prompter.dart';

/// genui renders text through Markdown (a [RichText]), so match on the rendered
/// plain text rather than a [Text] widget.
Finder richTextContaining(String value) {
  return find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText().contains(value),
  );
}

void main() {
  testWidgets('GenUiPrompter renders a decision and reports selection',
      (WidgetTester tester) async {
    final prompter = GenUiPrompter();
    AgentOption? selected;
    prompter.onSelected = (option) => selected = option;

    const decision = AgentDecision(
      question: 'What should I look for?',
      subtitle: 'Pick one.',
      options: [
        AgentOption(
          label: 'Find prices',
          kind: AgentOptionKind.navigateFrom,
          value: 'https://example.com/oferta',
        ),
        AgentOption(
          label: 'List links',
          kind: AgentOptionKind.broaden,
          value: 'links',
        ),
      ],
    );

    // The agent generates the UI, then the host renders the surface.
    prompter.present(decision);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: prompter.build())),
    );
    await tester.pumpAndSettle();

    // The genui surface rendered the question and both options.
    expect(richTextContaining('What should I look for?'), findsOneWidget);
    expect(richTextContaining('Find prices'), findsOneWidget);
    expect(richTextContaining('List links'), findsOneWidget);

    // The first (primary) option is an ElevatedButton, the second a TextButton.
    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(find.byType(TextButton), findsOneWidget);

    // Tapping the second option reports it back to the host.
    await tester.tap(find.byType(TextButton));
    await tester.pump();

    expect(selected, isNotNull);
    expect(selected!.value, 'links');
    expect(selected!.kind, AgentOptionKind.broaden);

    prompter.dispose();
  });
}


