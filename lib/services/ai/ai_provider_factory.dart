import 'package:firebase_core/firebase_core.dart';

import 'firebase_ai_provider.dart';
import 'heuristic_provider.dart';
import 'llm_provider.dart';

/// Selects the active [LlmProvider] and transparently falls back to the offline
/// engine.
///
/// Tiering (premium/paid API is intentionally out of scope here):
/// * **Offline / free** → [HeuristicProvider] — always available, $0, private.
/// * **Standard cloud** → [FirebaseAiProvider] (Gemini Flash) — used only when
///   Firebase initialised successfully *and* the user enabled cloud drafting.
///
/// Any cloud failure ([LlmException]) degrades gracefully to the heuristic
/// provider so email drafting never hard-fails.
class AiProviderFactory {
  AiProviderFactory._();

  /// Set once at startup by [initFirebase]. When false, only the offline
  /// provider is offered (no Firebase config / initialisation).
  static bool firebaseAvailable = false;

  static const LlmProvider offline = HeuristicProvider();

  /// Attempts to initialise Firebase. Safe to call without config: if no
  /// Firebase project is set up the app simply stays offline-only.
  static Future<void> initFirebase() async {
    try {
      await Firebase.initializeApp();
      firebaseAvailable = true;
    } catch (_) {
      firebaseAvailable = false;
    }
  }

  /// Drafts an email, preferring the cloud provider when [preferCloud] is set
  /// and available, otherwise (or on failure) using the offline provider.
  /// Returns the result plus which provider actually produced it.
  static Future<EmailDraftResult> draft(
    EmailDraftRequest request, {
    required bool preferCloud,
  }) async {
    if (preferCloud && firebaseAvailable) {
      try {
        return await FirebaseAiProvider().draftEmail(request);
      } on LlmException {
        // fall through to offline
      }
    }
    return offline.draftEmail(request);
  }
}

