// Widget tests for the StanHandel Lead Finder UI components.
//
// The full app requires an on-device ObjectBox store (platform plugins), so
// these tests exercise the pure presentation widgets instead.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:local_ai_web_scrapper/widgets/shared.dart';

void main() {
  testWidgets('LeadCard shows the headline, company and a price chip',
      (WidgetTester tester) async {
    const data = LeadCardData(
      company: 'StalCo Sp. z o.o.',
      what: 'Blacha ocynkowana 2mm',
      sourceUrl: 'https://example.pl/oferta',
      products: ['Blacha ocynkowana 2mm'],
      prices: ['5 zł/kg'],
      quantities: [],
      emails: ['biuro@example.pl'],
      phones: [],
      industries: ['Construction / structures'],
      score: 0.82,
      excerpt: 'Cennik blachy ocynkowanej.',
      source: 'example.pl',
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LeadCard(lead: data))),
    );

    expect(find.text('Blacha ocynkowana 2mm'), findsWidgets);
    expect(find.textContaining('StalCo'), findsOneWidget);
    expect(find.text('5 zł/kg'), findsOneWidget);
    expect(find.text('82%'), findsOneWidget);
  });

  testWidgets('EmptyState renders its title, message and optional action',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyState(
            symbol: 'tray',
            title: 'No leads yet',
            message: 'Run a search to collect leads.',
            action: FilledButton(onPressed: () {}, child: const Text('Add')),
          ),
        ),
      ),
    );

    expect(find.text('No leads yet'), findsOneWidget);
    expect(find.text('Run a search to collect leads.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Add'), findsOneWidget);
  });
}


