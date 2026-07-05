import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../generated/locale_keys.g.dart';
import '../models/entities.dart';
import '../services/object_box.dart';
import '../services/outreach_controller.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/native_glass.dart';
import '../widgets/responsive.dart';
import '../widgets/shared.dart';

/// Review & edit screen for a single AI-generated outreach email.
///
/// The human stays in the loop: the user can tweak the subject/body, regenerate
/// with the AI, then send via their mail client (`mailto:`). Sending and replies
/// are tracked through [OutreachController].
class DraftEditorPage extends StatefulWidget {
  const DraftEditorPage({
    super.key,
    required this.objectBox,
    required this.draftId,
  });

  final ObjectBox objectBox;
  final int draftId;

  @override
  State<DraftEditorPage> createState() => _DraftEditorPageState();
}

class _DraftEditorPageState extends State<DraftEditorPage> {
  late final OutreachController _controller;
  late final TextEditingController _subject;
  late final TextEditingController _body;
  EmailDraftEntity? _draft;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = OutreachController(widget.objectBox);
    final draft = widget.objectBox.drafts.get(widget.draftId);
    _draft = draft;
    _subject = TextEditingController(text: draft?.subject ?? '');
    _body = TextEditingController(text: draft?.body ?? '');
  }

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  void _save() {
    final draft = _draft;
    if (draft == null) return;
    draft.subject = _subject.text.trim();
    draft.body = _body.text;
    _controller.saveEdits(draft);
    showGlassToast(context, LocaleKeys.draftEditor_toasts_saved.tr());
  }

  Future<void> _regenerate() async {
    final draft = _draft;
    if (draft == null) return;
    final leadEntity = _findLead(draft.leadDedupeKey);
    if (leadEntity == null) {
      showGlassToast(context, LocaleKeys.draftEditor_toasts_leadGone.tr());
      return;
    }
    setState(() => _busy = true);
    try {
      final updated = await _controller.generateDraft(leadEntity);
      if (!mounted) return;
      setState(() {
        _draft = updated;
        _subject.text = updated.subject;
        _body.text = updated.body;
      });
      showGlassToast(
        context,
        LocaleKeys.draftEditor_toasts_regenerated.tr(namedArgs: {'provider': updated.generatedBy}),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  LeadEntity? _findLead(String dedupeKey) {
    final all = widget.objectBox.leads.getAll();
    for (final l in all) {
      if (l.dedupeKey == dedupeKey) return l;
    }
    return null;
  }

  Future<void> _send() async {
    final draft = _draft;
    if (draft == null) return;
    if (draft.toEmail.isEmpty) {
      showGlassToast(context, LocaleKeys.draftEditor_toasts_noEmail.tr());
      return;
    }
    _save();
    final ok = await _controller.send(draft);
    if (!mounted) return;
    showGlassToast(
      context,
      ok ? LocaleKeys.draftEditor_toasts_mailOpened.tr() : LocaleKeys.draftEditor_toasts_noMailApp.tr(),
    );
    if (ok) setState(() {});
  }

  void _markReplied() {
    final draft = _draft;
    if (draft == null) return;
    _controller.markReplied(draft);
    showGlassToast(context, LocaleKeys.draftEditor_toasts_markedReplied.tr());
    setState(() {});
  }

  Future<void> _delete() async {
    final draft = _draft;
    if (draft == null) return;
    _controller.delete(draft);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: glassAppBar(
          title: LocaleKeys.draftEditor_pageTitle.tr(),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: AdaptiveIconButton(
                symbol: 'trash',
                iconColor: CupertinoColors.destructiveRed,
                size: 36,
                onPressed: _delete,
              ),
            ),
          ],
        ),
        body: draft == null
            ? EmptyState(
                symbol: 'exclamationmark.triangle',
                title: LocaleKeys.draftEditor_notFound_title.tr(),
                message: LocaleKeys.draftEditor_notFound_message.tr(),
              )
            : ListView(
                padding: EdgeInsets.fromLTRB(16, navContentInset(context), 16, 32),
                children: [
                  ContentWidthConstraint(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(draft.company, style: StanHandelTheme.titleSmall),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  glassIcon('envelope', size: 15, color: StanHandelTheme.primary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      draft.toEmail.isEmpty
                                          ? LocaleKeys.draftEditor_noEmailAddress.tr()
                                          : draft.toEmail,
                                      style: StanHandelTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  InfoChip(symbol: 'sparkles', label: draft.generatedBy),
                                  InfoChip(symbol: _statusSymbol(draft.status), label: draft.status.name),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(LocaleKeys.draftEditor_subject.tr(), style: StanHandelTheme.labelLarge),
                        const SizedBox(height: 6),
                        GlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: CupertinoTextField.borderless(
                            controller: _subject,
                            style: StanHandelTheme.body,
                            placeholder: LocaleKeys.draftEditor_subjectPlaceholder.tr(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(LocaleKeys.draftEditor_body.tr(), style: StanHandelTheme.labelLarge),
                        const SizedBox(height: 6),
                        GlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: CupertinoTextField.borderless(
                            controller: _body,
                            style: StanHandelTheme.body,
                            maxLines: 16,
                            minLines: 8,
                            placeholder: LocaleKeys.draftEditor_bodyPlaceholder.tr(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: AdaptiveTextButton(
                                label: _busy
                                    ? LocaleKeys.draftEditor_working.tr()
                                    : LocaleKeys.draftEditor_regenerate.tr(),
                                tint: StanHandelTheme.secondary,
                                onPressed: _busy ? null : _regenerate,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AdaptiveTextButton(
                                label: LocaleKeys.draftEditor_save.tr(),
                                tint: StanHandelTheme.contrast2,
                                onPressed: _busy ? null : _save,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        AdaptiveTextButton(
                          label: LocaleKeys.draftEditor_send.tr(),
                          tint: StanHandelTheme.primary,
                          onPressed: _busy ? null : _send,
                        ),
                        if (draft.status == EmailStatus.sent) ...[
                          const SizedBox(height: 10),
                          CupertinoButton(
                            onPressed: _markReplied,
                            child: Text(LocaleKeys.draftEditor_markReplied.tr()),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _statusSymbol(EmailStatus status) => switch (status) {
        EmailStatus.draft => 'square.and.pencil',
        EmailStatus.approved => 'checkmark.circle',
        EmailStatus.sent => 'paperplane',
        EmailStatus.replied => 'arrow.uturn.left',
        EmailStatus.bounced => 'exclamationmark.triangle',
      };
}
