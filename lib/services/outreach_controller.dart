import '../models/entities.dart';
import 'ai/ai_provider_factory.dart';
import 'ai/llm_provider.dart';
import 'email/email_service.dart';
import 'object_box.dart';

/// Orchestrates outreach: turning a persisted [LeadEntity] into an
/// AI-generated [EmailDraftEntity], letting the user edit it, and sending it
/// (via `mailto:`) while recording tracking events.
///
/// It sits between the UI and the AI/email/persistence services so the pages
/// stay thin and the drafting/sending policy lives in one place.
class OutreachController {
  OutreachController(this.box, {EmailService? email})
      : _email = email ?? const EmailService();

  final ObjectBox box;
  final EmailService _email;

  /// Generates (or regenerates) a draft for [lead] and upserts it, keyed by the
  /// lead's dedupe key so re-generating updates the same draft.
  Future<EmailDraftEntity> generateDraft(
    LeadEntity lead, {
    EmailTone? tone,
    EmailLanguage? language,
  }) async {
    final profile = box.senderProfile();
    final request = EmailDraftRequest(
      lead: _toLeadContext(lead),
      sender: _toSenderProfile(profile),
      tone: tone,
      language: language,
    );

    final result = await AiProviderFactory.draft(
      request,
      preferCloud: profile.useCloudAi,
    );

    final draft = box.draftForLead(lead.dedupeKey) ??
        EmailDraftEntity(leadDedupeKey: lead.dedupeKey);
    draft.company = lead.company;
    draft.toEmail = _emailOf(lead);
    draft.subject = result.subject;
    draft.body = result.body;
    draft.generatedBy = result.generatedBy;
    draft.status = EmailStatus.draft;
    draft.createdAt = DateTime.now();
    draft.id = box.saveDraft(draft, event: OutreachEventType.drafted);
    return draft;
  }

  /// Persists manual edits to a draft.
  void saveEdits(EmailDraftEntity draft) =>
      box.saveDraft(draft, event: OutreachEventType.edited);

  /// Opens the mail composer for [draft]; on success marks it sent + logs it.
  Future<bool> send(EmailDraftEntity draft) async {
    final ok = await _email.sendViaMailto(
      toEmail: draft.toEmail,
      subject: draft.subject,
      body: draft.body,
    );
    if (ok) {
      draft.status = EmailStatus.sent;
      draft.sentAt = DateTime.now();
      box.saveDraft(draft, event: OutreachEventType.sent);
    }
    return ok;
  }

  void markReplied(EmailDraftEntity draft) {
    draft.status = EmailStatus.replied;
    box.saveDraft(draft, event: OutreachEventType.replied);
  }

  void delete(EmailDraftEntity draft) => box.drafts.remove(draft.id);

  // ---- mapping helpers ----------------------------------------------------

  static String _emailOf(LeadEntity lead) =>
      lead.emails.isNotEmpty ? lead.emails.first : '';

  static LeadContext _toLeadContext(LeadEntity lead) => LeadContext(
        company: lead.company,
        what: lead.what,
        products: lead.products,
        industries: lead.industries,
        excerpt: lead.excerpt,
        sourceUrl: lead.sourceUrl,
        toEmail: _emailOf(lead),
      );

  static SenderProfile _toSenderProfile(SenderProfileEntity e) => SenderProfile(
        companyName: e.companyName,
        senderName: e.senderName,
        productBlurb: e.productBlurb,
        signature: e.signature,
        replyToEmail: e.replyToEmail,
        websiteUrl: e.websiteUrl,
        tone: EmailTone.values[
            e.toneIndex.clamp(0, EmailTone.values.length - 1)],
        language: EmailLanguage.values[
            e.languageIndex.clamp(0, EmailLanguage.values.length - 1)],
      );
}

