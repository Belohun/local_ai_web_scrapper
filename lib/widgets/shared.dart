import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../generated/locale_keys.g.dart';
import '../models/agent_models.dart';
import '../models/entities.dart';
import '../theme.dart';
import 'native_glass.dart';

/// A view-model bridging the domain [Lead] and the persisted [LeadEntity] so a
/// single [LeadCard] can render both.
class LeadCardData {
  const LeadCardData({
    required this.company,
    required this.what,
    required this.sourceUrl,
    required this.products,
    required this.prices,
    required this.quantities,
    required this.emails,
    required this.phones,
    required this.industries,
    required this.score,
    this.excerpt,
    this.source,
  });

  final String company;
  final String what;
  final String sourceUrl;
  final List<String> products;
  final List<String> prices;
  final List<String> quantities;
  final List<String> emails;
  final List<String> phones;
  final List<String> industries;
  final double score;
  final String? excerpt;

  /// Optional origin label (e.g. the saved site) shown on the aggregate page.
  final String? source;

  bool get hasContact => emails.isNotEmpty || phones.isNotEmpty;
  String? get primaryPrice => prices.isNotEmpty ? prices.first : null;
  String? get primaryQuantity =>
      quantities.isNotEmpty ? quantities.first : null;
  String? get primaryContact => emails.isNotEmpty
      ? emails.first
      : (phones.isNotEmpty ? phones.first : null);

  factory LeadCardData.fromLead(Lead l) => LeadCardData(
        company: l.company,
        what: l.what,
        sourceUrl: l.sourceUrl,
        products: l.products,
        prices: l.prices,
        quantities: l.quantities,
        emails: l.emails,
        phones: l.phones,
        industries: l.industries,
        score: l.score,
        excerpt: l.excerpt,
      );

  factory LeadCardData.fromEntity(LeadEntity e, {String? source}) =>
      LeadCardData(
        company: e.company,
        what: e.what,
        sourceUrl: e.sourceUrl,
        products: e.products,
        prices: e.prices,
        quantities: e.quantities,
        emails: e.emails,
        phones: e.phones,
        industries: e.industries,
        score: e.score,
        excerpt: e.excerpt,
        source: source,
      );
}

/// A structured, expandable lead card.
class LeadCard extends StatelessWidget {
  const LeadCard({super.key, required this.lead});

  final LeadCardData lead;

  @override
  Widget build(BuildContext context) {
    final headlineChips = <Widget>[
      if (lead.primaryPrice != null)
        InfoChip(symbol: 'tag', label: lead.primaryPrice!),
      if (lead.primaryQuantity != null)
        InfoChip(symbol: 'scalemass', label: lead.primaryQuantity!),
      if (lead.hasContact)
        InfoChip(symbol: 'at', label: lead.primaryContact!),
    ];

    return GlassCard(
      child: GlassExpansionTile(
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: StanHandelTheme.primary,
            shape: BoxShape.circle,
          ),
          child: Text(
            '${(lead.score * 100).round()}%',
            style: const TextStyle(
              fontSize: 11,
              color: CupertinoColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        title: Text(
          lead.what,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: StanHandelTheme.body.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              lead.source != null
                  ? '${lead.company}  •  ${lead.source}'
                  : lead.company,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StanHandelTheme.bodySmall,
            ),
            if (headlineChips.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: -6, children: headlineChips),
            ],
          ],
        ),
        children: [
          if (lead.products.isNotEmpty)
            _LeadSection(
              symbol: 'shippingbox',
              title: LocaleKeys.shared_leadCard_whatTheyOffer.tr(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final pr in lead.products)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $pr', style: StanHandelTheme.body),
                    ),
                ],
              ),
            ),
          if (lead.prices.isNotEmpty)
            _LeadChipsSection(
              symbol: 'creditcard',
              title: LocaleKeys.shared_leadCard_prices.tr(),
              values: lead.prices,
            ),
          if (lead.quantities.isNotEmpty)
            _LeadChipsSection(
              symbol: 'scalemass',
              title: LocaleKeys.shared_leadCard_quantities.tr(),
              values: lead.quantities,
            ),
          if (lead.industries.isNotEmpty)
            _LeadChipsSection(
              symbol: 'building.2',
              title: LocaleKeys.shared_leadCard_industries.tr(),
              values: lead.industries,
            ),
          if (lead.hasContact)
            _LeadSection(
              symbol: 'person.text.rectangle',
              title: LocaleKeys.shared_leadCard_contact.tr(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lead.company,
                      style: StanHandelTheme.body
                          .copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  for (final e in lead.emails)
                    CopyableRow(symbol: 'envelope', value: e),
                  for (final ph in lead.phones)
                    CopyableRow(symbol: 'phone', value: ph),
                ],
              ),
            ),
          if (lead.excerpt != null)
            _LeadSection(
              symbol: 'note.text',
              title: LocaleKeys.shared_leadCard_excerpt.tr(),
              child: Text(lead.excerpt!, style: StanHandelTheme.body),
            ),
          CopyableRow(symbol: 'link', value: lead.sourceUrl),
        ],
      ),
    );
  }
}

/// A Cupertino expand/collapse tile (replacing Material's `ExpansionTile`).
class GlassExpansionTile extends StatefulWidget {
  const GlassExpansionTile({
    super.key,
    required this.title,
    required this.children,
    this.leading,
    this.subtitle,
    this.childrenPadding = const EdgeInsets.fromLTRB(16, 0, 16, 12),
  });

  final Widget title;
  final Widget? leading;
  final Widget? subtitle;
  final List<Widget> children;
  final EdgeInsetsGeometry childrenPadding;

  @override
  State<GlassExpansionTile> createState() => _GlassExpansionTileState();
}

class _GlassExpansionTileState extends State<GlassExpansionTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.leading != null) ...[
                  widget.leading!,
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      widget.title,
                      if (widget.subtitle != null) widget.subtitle!,
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(
                    CupertinoIcons.chevron_down,
                    size: 18,
                    color: StanHandelTheme.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          curve: Curves.easeOut,
          child: _expanded
              ? Padding(
                  padding: widget.childrenPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: widget.children,
                  ),
                )
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }
}

class _LeadSection extends StatelessWidget {
  const _LeadSection({
    required this.symbol,
    required this.title,
    required this.child,
  });

  final String symbol;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              glassIcon(symbol, size: 16, color: StanHandelTheme.primary),
              const SizedBox(width: 6),
              Text(title, style: StanHandelTheme.labelLarge),
            ],
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _LeadChipsSection extends StatelessWidget {
  const _LeadChipsSection({
    required this.symbol,
    required this.title,
    required this.values,
  });

  final String symbol;
  final String title;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    return _LeadSection(
      symbol: symbol,
      title: title,
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [for (final v in values) InfoChip(label: v)],
      ),
    );
  }
}

/// A small pill-shaped chip rendered in pure Cupertino.
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.label, this.symbol});

  final String label;
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: CupertinoColors.white.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CupertinoColors.white.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (symbol != null) ...[
            glassIcon(symbol!, size: 13, color: StanHandelTheme.contrast),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: StanHandelTheme.bodySmall
                .copyWith(color: StanHandelTheme.contrast, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class CopyableRow extends StatelessWidget {
  const CopyableRow({super.key, required this.symbol, required this.value});

  final String symbol;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          glassIcon(symbol, size: 16, color: StanHandelTheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StanHandelTheme.body,
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.all(6),
            minimumSize: Size.zero,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted) {
                showGlassToast(context, LocaleKeys.shared_copiedToClipboard.tr());
              }
            },
            child: glassIcon('doc.on.clipboard',
                size: 16, color: StanHandelTheme.primary),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.symbol,
    required this.title,
    required this.message,
    this.action,
  });

  final String symbol;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          glassIcon(symbol, size: 56, color: StanHandelTheme.primary),
          const SizedBox(height: 16),
          Text(title, style: StanHandelTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: StanHandelTheme.bodyMedium,
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight.isFinite) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(child: content),
            ),
          );
        }
        return content;
      },
    );
  }
}

/// A live / static list of the agent's navigation steps.
class AgentTrace extends StatelessWidget {
  const AgentTrace({super.key, required this.steps, this.live = false});

  final List<AgentStep> steps;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              if (live)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CupertinoActivityIndicator(radius: 8),
                ),
              if (live) const SizedBox(width: 8),
              Text(
                live ? LocaleKeys.shared_agent_navigating.tr() : LocaleKeys.shared_agent_navigation.tr(),
                style: StanHandelTheme.titleSmall,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: steps.length,
            itemBuilder: (context, index) {
              final step = steps[steps.length - 1 - index];
              return StepTile(step: step);
            },
          ),
        ),
      ],
    );
  }
}

class StepTile extends StatelessWidget {
  const StepTile({super.key, required this.step});

  final AgentStep step;

  ({String symbol, Color color}) _visual() {
    switch (step.kind) {
      case AgentStepKind.start:
        return (symbol: 'flag', color: StanHandelTheme.primary);
      case AgentStepKind.visiting:
        return (symbol: 'globe', color: StanHandelTheme.primary);
      case AgentStepKind.searching:
        return (symbol: 'magnifyingglass', color: StanHandelTheme.accent);
      case AgentStepKind.found:
        return (symbol: 'checkmark.circle', color: CupertinoColors.activeGreen);
      case AgentStepKind.queued:
        return (symbol: 'text.badge.plus', color: StanHandelTheme.accent);
      case AgentStepKind.skip:
        return (symbol: 'forward.end', color: CupertinoColors.activeOrange);
      case AgentStepKind.info:
        return (symbol: 'info.circle', color: StanHandelTheme.secondary);
      case AgentStepKind.done:
        return (
          symbol: 'checkmark.circle.fill',
          color: CupertinoColors.activeGreen
        );
      case AgentStepKind.error:
        return (symbol: 'exclamationmark.triangle', color: StanHandelTheme.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _visual();
    return Padding(
      padding: EdgeInsets.only(
        left: 4.0 + step.depth * 16.0,
        top: 6,
        bottom: 6,
        right: 4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          glassIcon(v.symbol, size: 18, color: v.color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(step.message, style: StanHandelTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// A titled card that frames a genui-generated decision surface.
class DecisionCard extends StatelessWidget {
  const DecisionCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      tint: StanHandelTheme.secondary,
      opacity: 0.32,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              glassIcon('sparkles', size: 18, color: StanHandelTheme.primary),
              const SizedBox(width: 8),
              Text(
                LocaleKeys.shared_agent_needsInput.tr(),
                style: StanHandelTheme.labelLarge
                    .copyWith(color: StanHandelTheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

