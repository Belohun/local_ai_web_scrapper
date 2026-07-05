/// Provider-agnostic AI layer.
///
/// The app never talks to a concrete AI backend directly — it goes through
/// [LlmProvider]. This mirrors how [RelevanceModel] is already an on-device
/// stand-in for a real model: swapping the backend (offline heuristic ↔
/// Firebase AI / Gemini) is a one-line change in [AiProviderFactory], and the
/// UI/tier logic never has to care which one is active.
library;

/// The desired voice for a generated outreach email.
enum EmailTone { formal, friendly, direct }

extension EmailToneLabel on EmailTone {
  String get label => switch (this) {
        EmailTone.formal => 'Formal',
        EmailTone.friendly => 'Friendly',
        EmailTone.direct => 'Direct',
      };
}

/// The language an email should be written in.
enum EmailLanguage { auto, polish, english }

extension EmailLanguageLabel on EmailLanguage {
  String get label => switch (this) {
        EmailLanguage.auto => 'Auto-detect',
        EmailLanguage.polish => 'Polish',
        EmailLanguage.english => 'English',
      };
}

/// Who is sending — the metal-trading business's own profile, used to
/// personalise every generated email.
class SenderProfile {
  const SenderProfile({
    required this.companyName,
    this.senderName = '',
    this.productBlurb = '',
    this.signature = '',
    this.replyToEmail = '',
    this.websiteUrl = '',
    this.tone = EmailTone.friendly,
    this.language = EmailLanguage.auto,
  });

  final String companyName;
  final String senderName;

  /// One or two sentences describing what the sender offers.
  final String productBlurb;

  /// Free-text signature block appended to the email.
  final String signature;
  final String replyToEmail;
  final String websiteUrl;
  final EmailTone tone;
  final EmailLanguage language;
}

/// Everything the model needs to know about the prospect being contacted.
class LeadContext {
  const LeadContext({
    required this.company,
    required this.what,
    this.products = const [],
    this.industries = const [],
    this.excerpt,
    this.sourceUrl = '',
    this.toEmail = '',
  });

  final String company;
  final String what;
  final List<String> products;
  final List<String> industries;
  final String? excerpt;
  final String sourceUrl;
  final String toEmail;
}

/// A request to draft a cold outreach email.
class EmailDraftRequest {
  EmailDraftRequest({
    required this.lead,
    required this.sender,
    EmailTone? tone,
    EmailLanguage? language,
  })  : tone = tone ?? sender.tone,
        language = language ?? sender.language;

  final LeadContext lead;
  final SenderProfile sender;
  final EmailTone tone;
  final EmailLanguage language;
}

/// A generated email.
class EmailDraftResult {
  const EmailDraftResult({
    required this.subject,
    required this.body,
    required this.generatedBy,
  });

  final String subject;
  final String body;

  /// A label identifying which backend produced this (e.g. `gemini-2.0-flash`
  /// or `on-device-template`), stored on the draft for traceability.
  final String generatedBy;
}

/// Thrown when a provider cannot produce a result (network/config/parse error),
/// so the caller can fall back to the offline provider.
class LlmException implements Exception {
  LlmException(this.message);
  final String message;
  @override
  String toString() => 'LlmException: $message';
}

/// A swappable AI backend.
abstract class LlmProvider {
  /// Short identifier surfaced in the UI and stored on drafts.
  String get name;

  /// Whether this provider runs fully on-device (no network, no cost).
  bool get runsOffline;

  /// Drafts a cold outreach email for the given lead + sender.
  Future<EmailDraftResult> draftEmail(EmailDraftRequest request);
}

/// Detects whether some lead text is Polish, so the offline provider (and the
/// prompt for cloud providers) can pick the right language when set to auto.
EmailLanguage detectLanguage(String text) {
  final lower = text.toLowerCase();
  if (RegExp(r'[ąćęłńóśźż]').hasMatch(lower)) return EmailLanguage.polish;
  const plWords = [
    ' oraz ', ' dla ', ' firma', ' stal', ' oferta', ' cennik', ' hurt',
    ' sprzeda', ' produkt', ' dostaw', ' współprac', ' kontakt',
  ];
  final hits = plWords.where((w) => lower.contains(w)).length;
  return hits >= 2 ? EmailLanguage.polish : EmailLanguage.english;
}


