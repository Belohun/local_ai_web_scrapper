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
import 'draft_editor_page.dart';

/// The outreach hub: turn leads-with-contacts into AI-drafted emails, review
/// them, send via the mail app, and track what happened.
class OutreachPage extends StatefulWidget {
  const OutreachPage({super.key, required this.objectBox});

  final ObjectBox objectBox;

  @override
  State<OutreachPage> createState() => _OutreachPageState();
}

class _OutreachPageState extends State<OutreachPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: glassAppBar(title: LocaleKeys.outreach_pageTitle.tr(), autoBack: false),
      body: Column(
        children: [
          SizedBox(height: navContentInset(context)),
          ContentWidthConstraint(
            child: _StatsHeader(objectBox: widget.objectBox),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ContentWidthConstraint(
              child: AdaptiveSegmentedControl(
                labels: [
                  LocaleKeys.outreach_tabs_contacts.tr(),
                  LocaleKeys.outreach_tabs_drafts.tr(),
                ],
                sfSymbols: const [
                  GlassSymbol('person.text.rectangle', size: 18),
                  GlassSymbol('envelope', size: 18),
                ],
                selectedIndex: _tab,
                color: StanHandelTheme.contrast2,
                onValueChanged: (i) => setState(() => _tab = i),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _ContactsTab(objectBox: widget.objectBox),
                _DraftsTab(objectBox: widget.objectBox),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Aggregate outreach counters shown above the tabs.
class _StatsHeader extends StatelessWidget {
  const _StatsHeader({required this.objectBox});

  final ObjectBox objectBox;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<EmailDraftEntity>>(
      stream: objectBox.watchDrafts(),
      builder: (context, snapshot) {
        final stats = objectBox.outreachStats();
        final drafted = snapshot.data?.length ?? 0;
        final sent = stats[OutreachEventType.sent] ?? 0;
        final replied = stats[OutreachEventType.replied] ?? 0;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              _StatChip(symbol: 'square.and.pencil', label: LocaleKeys.outreach_stats_drafts.tr(), value: drafted),
              const SizedBox(width: 8),
              _StatChip(symbol: 'paperplane', label: LocaleKeys.outreach_stats_sent.tr(), value: sent),
              const SizedBox(width: 8),
              _StatChip(symbol: 'arrow.uturn.left', label: LocaleKeys.outreach_stats_replies.tr(), value: replied),
            ],
          ),
        );
      },
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.symbol,
    required this.label,
    required this.value,
  });

  final String symbol;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Column(
          children: [
            glassIcon(symbol, size: 18, color: StanHandelTheme.primary),
            const SizedBox(height: 4),
            Text('$value', style: StanHandelTheme.titleSmall),
            Text(label, style: StanHandelTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

// ---- Contacts tab: leads with an email, ready to draft --------------------

class _ContactsTab extends StatefulWidget {
  const _ContactsTab({required this.objectBox});

  final ObjectBox objectBox;

  @override
  State<_ContactsTab> createState() => _ContactsTabState();
}

class _ContactsTabState extends State<_ContactsTab> {
  late final OutreachController _controller;
  int? _busyLeadId;

  @override
  void initState() {
    super.initState();
    _controller = OutreachController(widget.objectBox);
  }

  Future<void> _draftAndOpen(LeadEntity lead) async {
    setState(() => _busyLeadId = lead.id);
    try {
      final existing = widget.objectBox.draftForLead(lead.dedupeKey);
      final draft = existing ?? await _controller.generateDraft(lead);
      if (!mounted) return;
      _open(draft.id);
    } finally {
      if (mounted) setState(() => _busyLeadId = null);
    }
  }

  void _open(int draftId) {
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => DraftEditorPage(
          objectBox: widget.objectBox,
          draftId: draftId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LeadEntity>>(
      stream: widget.objectBox.watchLeads(),
      builder: (context, snapshot) {
        final leads = (snapshot.data ?? const [])
            .where((l) => l.emails.isNotEmpty)
            .toList();
        if (leads.isEmpty) {
          return EmptyState(
            symbol: 'person.text.rectangle',
            title: LocaleKeys.outreach_contacts_empty_title.tr(),
            message: LocaleKeys.outreach_contacts_empty_message.tr(),
          );
        }
        return ContentWidthConstraint(
          child: ListView.separated(
            padding:
                EdgeInsets.fromLTRB(12, 4, 12, context.bottomBarInset + 10),
            itemCount: leads.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final lead = leads[index];
              final hasDraft =
                  widget.objectBox.draftForLead(lead.dedupeKey) != null;
              final busy = _busyLeadId == lead.id;
              return GlassCard(
                child: CupertinoListTile(
                  backgroundColor: const Color(0x00000000),
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  leading: glassIcon('at',
                      size: 26, color: StanHandelTheme.primary),
                  title: Text(
                    lead.company,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StanHandelTheme.body
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(lead.what,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StanHandelTheme.bodySmall),
                      Text(lead.emails.first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StanHandelTheme.bodySmall
                              .copyWith(color: StanHandelTheme.primary)),
                    ],
                  ),
                  trailing: busy
                      ? const CupertinoActivityIndicator(radius: 11)
                      : AdaptiveIconButton(
                          symbol: hasDraft ? 'square.and.pencil' : 'sparkles',
                          tint: StanHandelTheme.primary,
                          size: 40,
                          onPressed: () => _draftAndOpen(lead),
                        ),
                  onTap: busy ? null : () => _draftAndOpen(lead),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ---- Drafts tab -----------------------------------------------------------

class _DraftsTab extends StatelessWidget {
  const _DraftsTab({required this.objectBox});

  final ObjectBox objectBox;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<EmailDraftEntity>>(
      stream: objectBox.watchDrafts(),
      builder: (context, snapshot) {
        final drafts = snapshot.data ?? const [];
        if (drafts.isEmpty) {
          return EmptyState(
            symbol: 'envelope',
            title: LocaleKeys.outreach_drafts_empty_title.tr(),
            message: LocaleKeys.outreach_drafts_empty_message.tr(),
          );
        }
        return ContentWidthConstraint(
          child: ListView.separated(
            padding:
                EdgeInsets.fromLTRB(12, 4, 12, context.bottomBarInset + 10),
            itemCount: drafts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final draft = drafts[index];
              return GlassCard(
                child: CupertinoListTile(
                  backgroundColor: const Color(0x00000000),
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                  leading: glassIcon(_statusSymbol(draft.status),
                      size: 24, color: _statusColor(draft.status)),
                  title: Text(
                    draft.subject.isEmpty
                        ? LocaleKeys.outreach_drafts_noSubject.tr()
                        : draft.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StanHandelTheme.body
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text('${draft.company} • ${draft.toEmail}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StanHandelTheme.bodySmall),
                      Text(draft.status.name,
                          style: StanHandelTheme.bodySmall.copyWith(
                              color: _statusColor(draft.status),
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                  trailing: glassIcon('chevron.down',
                      size: 16, color: StanHandelTheme.accent),
                  onTap: () => Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) => DraftEditorPage(
                        objectBox: objectBox,
                        draftId: draft.id,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  String _statusSymbol(EmailStatus status) => switch (status) {
        EmailStatus.draft => 'square.and.pencil',
        EmailStatus.approved => 'checkmark.circle',
        EmailStatus.sent => 'paperplane',
        EmailStatus.replied => 'arrow.uturn.left',
        EmailStatus.bounced => 'exclamationmark.triangle',
      };

  Color _statusColor(EmailStatus status) => switch (status) {
        EmailStatus.draft => StanHandelTheme.accent,
        EmailStatus.approved => StanHandelTheme.secondary,
        EmailStatus.sent => CupertinoColors.activeGreen,
        EmailStatus.replied => CupertinoColors.activeBlue,
        EmailStatus.bounced => StanHandelTheme.error,
      };
}

