import 'package:flutter/widgets.dart';

/// Screen-size classification used to drive the adaptive layout.
///
/// The app targets phones (compact), tablets / small desktop windows (medium)
/// and large desktop windows (expanded). Navigation switches from a floating
/// bottom bar on [compact] to a persistent side rail on [medium]/[expanded],
/// and page content is centred and width-constrained on the larger classes so
/// list rows don't stretch uncomfortably wide on macOS / Windows.
enum FormFactor { compact, medium, expanded }

/// Layout breakpoints (logical pixels), loosely following Material 3 windows.
class Breakpoints {
  Breakpoints._();

  /// Below this width we render a phone-style compact layout.
  static const double medium = 640;

  /// At/above this width we render the full desktop layout.
  static const double expanded = 1024;

  /// Width at/above which a persistent side navigation rail replaces the
  /// floating bottom tab bar.
  static const double sideNavigation = 800;

  /// Maximum width a single content column is allowed to grow to on desktop.
  static const double contentMaxWidth = 860;
}

/// Resolves the [FormFactor] for the current [BuildContext].
FormFactor formFactorOf(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= Breakpoints.expanded) return FormFactor.expanded;
  if (width >= Breakpoints.medium) return FormFactor.medium;
  return FormFactor.compact;
}

/// Convenience responsive getters on [BuildContext].
extension ResponsiveContext on BuildContext {
  FormFactor get formFactor => formFactorOf(this);

  bool get isCompact => formFactor == FormFactor.compact;
  bool get isExpanded => formFactor == FormFactor.expanded;

  /// True when there is enough width to host a persistent side rail.
  bool get useSideNavigation =>
      MediaQuery.sizeOf(this).width >= Breakpoints.sideNavigation;

  /// Bottom padding a scroll view needs to clear the floating bottom bar on
  /// phones. When a side rail is used there is no bottom bar, so a small inset
  /// is enough.
  double get bottomBarInset => useSideNavigation ? 24 : 110;
}

/// Centres [child] and constrains it to a comfortable reading width on wide
/// screens, while letting it fill the width on phones.
class ContentWidthConstraint extends StatelessWidget {
  const ContentWidthConstraint({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.contentMaxWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

