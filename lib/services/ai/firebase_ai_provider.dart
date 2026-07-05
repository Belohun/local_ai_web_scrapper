import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';

import 'llm_provider.dart';

/// Cloud [LlmProvider] backed by **Firebase AI Logic** (Gemini).
///
/// This is the "standard cloud tier" from the architecture: cheap, strongly
/// multilingual (great for Polish + English prospects), and first-class on
/// Flutter across mobile and desktop. Firebase AI holds the API credentials, so
/// no key ships in the client.
///
/// Gemini Flash is used by default — the best cost/quality balance for short,
/// structured outreach copy. On any failure ([LlmException]) the caller falls
/// back to the offline [HeuristicProvider], so the app never hard-fails.
class FirebaseAiProvider implements LlmProvider {
  FirebaseAiProvider({this.modelId = 'gemini-2.0-flash'});

  /// The Gemini model id (Flash by default for low cost).
  final String modelId;

  @override
  String get name => modelId;

  @override
  bool get runsOffline => false;

  GenerativeModel _model() {
    return FirebaseAI.googleAI().generativeModel(
      model: modelId,
      generationConfig: GenerationConfig(
        temperature: 0.7,
        responseMimeType: 'application/json',
        responseSchema: Schema.object(
          properties: {
            'subject': Schema.string(),
            'body': Schema.string(),
          },
        ),
      ),
    );
  }

  @override
  Future<EmailDraftResult> draftEmail(EmailDraftRequest request) async {
    final prompt = _buildPrompt(request);
    try {
      final response = await _model().generateContent([Content.text(prompt)]);
      final text = response.text;
      if (text == null || text.trim().isEmpty) {
        throw LlmException('Empty response from $modelId.');
      }
      final json = jsonDecode(text) as Map<String, dynamic>;
      final subject = (json['subject'] as String?)?.trim() ?? '';
      final body = (json['body'] as String?)?.trim() ?? '';
      if (subject.isEmpty || body.isEmpty) {
        throw LlmException('Model returned no subject/body.');
      }
      return EmailDraftResult(subject: subject, body: body, generatedBy: name);
    } on LlmException {
      rethrow;
    } catch (e) {
      throw LlmException('Firebase AI request failed: $e');
    }
  }

  String _buildPrompt(EmailDraftRequest request) {
    final lead = request.lead;
    final sender = request.sender;

    final language = switch (request.language) {
      EmailLanguage.polish => 'Polish',
      EmailLanguage.english => 'English',
      EmailLanguage.auto => 'the same language as the prospect '
          '(Polish if the prospect details look Polish, otherwise English)',
    };

    return '''
You are a B2B sales assistant for a steel/metal trading business. Write a short,
personalised cold outreach email to a prospect. Return ONLY JSON with "subject"
and "body" fields.

Write in $language. Tone: ${request.tone.label.toLowerCase()}.
Keep the body under 140 words. Be concrete, not salesy. Do NOT invent facts.
End the body with a one-line opt-out notice (in the chosen language) telling the
recipient how to unsubscribe.

SENDER:
- Company: ${sender.companyName}
- Contact person: ${sender.senderName.isEmpty ? '(none)' : sender.senderName}
- What we offer: ${sender.productBlurb.isEmpty ? 'steel & metal products (sheets, pipes, profiles, bars, stainless, galvanised), cutting & bending' : sender.productBlurb}
- Reply-to: ${sender.replyToEmail.isEmpty ? '(none)' : sender.replyToEmail}
- Website: ${sender.websiteUrl.isEmpty ? '(none)' : sender.websiteUrl}
- Signature to use: ${sender.signature.isEmpty ? '(build a simple one from the fields above)' : sender.signature}

PROSPECT:
- Company: ${lead.company}
- Interest / what they offer or need: ${lead.what}
- Products mentioned: ${lead.products.isEmpty ? '(none)' : lead.products.join('; ')}
- Relevant industries: ${lead.industries.isEmpty ? '(none)' : lead.industries.join('; ')}
- Context excerpt: ${lead.excerpt ?? '(none)'}
''';
  }
}

