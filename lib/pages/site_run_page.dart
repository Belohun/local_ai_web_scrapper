import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../generated/locale_keys.g.dart';
import '../models/agent_models.dart';
import '../models/entities.dart';
import '../services/genui_prompter.dart';
import '../services/object_box.dart';
import '../services/scraper_agent.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/native_glass.dart';
import '../widgets/responsive.dart';
import '../widgets/shared.dart';

/// Runs the prospecting agent for a single saved [SiteEntity], shows the live
/// navigation trace and the resulting leads, then persists everything.
class SiteRunPage extends StatefulWidget {
  const SiteRunPage({super.key, required this.site, required this.objectBox});

  final SiteEntity site;
  final ObjectBox objectBox;

  @override
  State<SiteRunPage> createState() => _SiteRunPageState();
}

class _SiteRunPageState extends State<SiteRunPage> {
  late final ScraperAgent _agent;
  final _prompter = GenUiPrompter();

  bool _running = false;
  double _maxPages = 8;
  String _seedUrl = '';
  final List<AgentStep> _steps = [];
  AgentReport? _report;
  AgentDecision? _decision;

  /// Leads found by previous runs in this session (e.g. before a pivot). They
  /// are carried over and merged with each new run so pivoting never discards
  /// the leads gathered so far.
  final List<Lead> _carriedLeads = [];

  @override
  void initState() {
    super.initState();
    // Build a relevance model reflecting the user's saved settings.
    _agent = ScraperAgent(model: widget.objectBox.buildModel());
    _seedUrl = widget.site.url;
    _prompter.onSelected = _onOptionSelected;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAgent());
  }

  @override
  void dispose() {
    _prompter.dispose();
    super.dispose();
  }

  Future<void> _runAgent() async {
    _prompter.clear();
    setState(() {
      _running = true;
      _steps.clear();
      _report = null;
      _decision = null;
    });

    final report = await _agent.run(
      seedUrl: _seedUrl,
      maxPages: _maxPages.round(),
      onStep: (step) {
        if (!mounted) return;
        setState(() => _steps.add(step));
      },
    );

    if (!mounted) return;

    // Merge the leads carried over from earlier runs (e.g. before a pivot) with
    // the ones just found, so previously gathered leads are never lost.
    final effective = report.isSuccess && _carriedLeads.isNotEmpty
        ? AgentReport(
            seedUrl: report.seedUrl,
            leads: _mergeLeads(_carriedLeads, report.leads),
            steps: report.steps,
            pagesVisited: report.pagesVisited,
            error: report.error,
            decision: report.decision,
          )
        : report;

    if (effective.decision != null) {
      _prompter.present(effective.decision!);
    } else {
      _prompter.clear();
    }

    _persist(effective);

    setState(() {
      _running = false;
      _report = effective;
      _decision = effective.decision;
    });
  }

  /// Re-runs the agent from scratch, discarding any leads carried over from
  /// previous pivots (used by the manual refresh / "try again" actions).
  Future<void> _restart() async {
    _carriedLeads.clear();
    await _runAgent();
  }

  /// Merges two lead lists, de-duplicating by the same fingerprint used for
  /// persistence and keeping the higher-scoring entry on conflict.
  List<Lead> _mergeLeads(List<Lead> previous, List<Lead> current) {
    final byKey = <String, Lead>{};
    for (final lead in [...previous, ...current]) {
      final key = _leadKey(lead);
      final existing = byKey[key];
      if (existing == null || lead.score > existing.score) {
        byKey[key] = lead;
      }
    }
    return byKey.values.toList();
  }

  String _leadKey(Lead lead) {
    final contact = lead.primaryContact ?? '';
    return '${widget.site.url.toLowerCase()}|${lead.company.toLowerCase()}'
        '|${lead.what.toLowerCase()}|${lead.sourceUrl.toLowerCase()}'
        '|${contact.toLowerCase()}';
  }

  /// Saves the leads for this site and updates its run status.
  void _persist(AgentReport report) {
    final site = widget.site;
    if (report.isSuccess) {
      widget.objectBox.replaceLeadsForSite(
        site.url,
        [
          for (final lead in report.leads)
            LeadEntity.fromLead(lead, siteUrl: site.url),
        ],
      );
    }

    site.lastRunAt = DateTime.now();
    site.lastLeadCount = report.leads.length;
    site.lastError = report.error;
    site.decisionQuestion = report.decision?.question;
    if (!report.isSuccess) {
      site.status = SiteStatus.error;
    } else if (report.decision != null || report.leads.isEmpty) {
      site.status = SiteStatus.needsAction;
    } else {
      site.status = SiteStatus.completed;
    }
    widget.objectBox.sites.put(site);
  }

  Future<void> _onOptionSelected(AgentOption option) async {
    switch (option.kind) {
      case AgentOptionKind.navigateFrom:
        _seedUrl = option.value;
        break;
      case AgentOptionKind.broaden:
        if (option.value == 'dismiss') {
          _prompter.clear();
          setState(() => _decision = null);
          return;
        }
        _maxPages = (_maxPages + 4).clamp(1, 15).toDouble();
        break;
    }
    // Carry over the leads gathered so far so the upcoming run (a pivot or a
    // broadened search) adds to them instead of replacing them.
    _carriedLeads
      ..clear()
      ..addAll(_report?.leads ?? const []);
    await _runAgent();
  }

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: glassAppBar(
          title: widget.site.displayName,
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: AdaptiveIconButton(
                symbol: 'arrow.clockwise',
                size: 36,
                enabled: !_running,
                onPressed: _running ? null : _restart,
              ),
            ),
          ],
        ),
        body: SafeArea(
            bottom: false,
            child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    if (_running) {
      return AgentTrace(steps: _steps, live: true);
    }

    final report = _report;
    if (report == null) {
      return const Center(child: CupertinoActivityIndicator(radius: 16));
    }

    if (!report.isSuccess) {
      return EmptyState(
        symbol: 'exclamationmark.triangle',
        title: LocaleKeys.siteRun_agentStopped_title.tr(),
        message: report.error ?? 'Unknown error',
        action: CupertinoButton.filled(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          onPressed: _restart,
          child: Text(LocaleKeys.siteRun_agentStopped_tryAgain.tr()),
        ),
      );
    }

    return _ResultsView(
      report: report,
      decisionSurface:
          _decision != null ? DecisionCard(child: _prompter.build()) : null,
    );
  }
}

class _ResultsView extends StatelessWidget {
  const _ResultsView({required this.report, this.decisionSurface});

  final AgentReport report;
  final Widget? decisionSurface;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16, navContentInset(context), 16, 24),
      children: [
        ContentWidthConstraint(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                LocaleKeys.siteRun_summary.tr(namedArgs: {
                  'leads': report.leads.length.toString(),
                  'pages': report.pagesVisited.toString(),
                }),
                style: StanHandelTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              if (decisionSurface != null) ...[
                decisionSurface!,
                const SizedBox(height: 12),
              ],
              GlassCard(
                child: GlassExpansionTile(
                  leading: glassIcon('map', size: 22, color: StanHandelTheme.primary),
                  title: Text(
                    LocaleKeys.siteRun_agentNavigation.tr(namedArgs: {
                      'steps': report.steps.length.toString(),
                    }),
                    style: StanHandelTheme.body,
                  ),
                  children: [
                    for (final step in report.steps) StepTile(step: step),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (report.isEmpty)
                EmptyState(
                  symbol: 'magnifyingglass',
                  title: LocaleKeys.siteRun_noLeads_title.tr(),
                  message: LocaleKeys.siteRun_noLeads_message.tr(),
                )
              else
                for (final lead in report.leads) ...[
                  LeadCard(lead: LeadCardData.fromLead(lead)),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

