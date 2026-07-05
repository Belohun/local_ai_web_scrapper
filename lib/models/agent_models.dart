// Models describing what the autonomous scraping agent does and finds.

/// The kind of action the agent took, used to pick an icon/colour in the UI.
enum AgentStepKind {
  start,
  visiting,
  searching,
  found,
  queued,
  skip,
  info,
  done,
  error
}

/// A single entry in the agent's live navigation trace.
class AgentStep {
  const AgentStep({
    required this.kind,
    required this.message,
    this.url,
    this.depth = 0,
  });

  final AgentStepKind kind;
  final String message;
  final String? url;
  final int depth;
}

/// A potential sales **lead** the agent assembled from a scraped page: what the
/// prospect offers / would buy, at what price and quantity, who they are and how
/// to reach them, plus which industries (relevant to StanHandel) they fit.
class Lead {
  const Lead({
    required this.company,
    required this.what,
    required this.sourceUrl,
    this.products = const [],
    this.prices = const [],
    this.quantities = const [],
    this.emails = const [],
    this.phones = const [],
    this.industries = const [],
    this.score = 0,
    this.excerpt,
  });

  /// Company / site name.
  final String company;

  /// Headline of what they would buy / what is offered (primary product).
  final String what;

  /// The page this lead came from.
  final String sourceUrl;

  final List<String> products;
  final List<String> prices;
  final List<String> quantities;
  final List<String> emails;
  final List<String> phones;

  /// Buyer industries (relevant to StanHandel's range) detected on the page.
  final List<String> industries;

  /// Lead strength (0..1).
  final double score;

  /// A short clean excerpt for the expanded view.
  final String? excerpt;

  bool get hasContact => emails.isNotEmpty || phones.isNotEmpty;
  String? get primaryPrice => prices.isNotEmpty ? prices.first : null;
  String? get primaryQuantity => quantities.isNotEmpty ? quantities.first : null;
  String? get primaryContact =>
      emails.isNotEmpty ? emails.first : (phones.isNotEmpty ? phones.first : null);
}

/// The final report produced by an agent run.
class AgentReport {
  const AgentReport({
    required this.seedUrl,
    required this.leads,
    required this.steps,
    required this.pagesVisited,
    this.error,
    this.decision,
  });

  final String seedUrl;
  final List<Lead> leads;
  final List<AgentStep> steps;
  final int pagesVisited;
  final String? error;

  /// Set when the agent decides that asking the user would help — to offer a
  /// pivot. Rendered with genui.
  final AgentDecision? decision;

  bool get isSuccess => error == null;
  bool get isEmpty => leads.isEmpty;
}

/// What an [AgentOption] does when the user picks it.
enum AgentOptionKind {
  /// Re-run starting from a different on-site URL ([AgentOption.value]) — a
  /// "pivot" to a more promising section.
  navigateFrom,

  /// Broaden the search (explore more pages).
  broaden,
}

/// A single choice the agent offers the user, rendered as a genui button.
class AgentOption {
  const AgentOption({
    required this.label,
    required this.kind,
    this.value = '',
    this.detail,
  });

  final String label;
  final AgentOptionKind kind;
  final String value;
  final String? detail;
}

/// A request from the agent for user input, surfaced through genui.
///
/// This is produced when user input would genuinely help the agent: the goal is
/// ambiguous, nothing was found, or there are promising unexplored branches the
/// agent could pivot into.
class AgentDecision {
  const AgentDecision({
    required this.question,
    required this.options,
    this.subtitle,
  });

  final String question;
  final String? subtitle;
  final List<AgentOption> options;
}



