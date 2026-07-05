import 'package:url_launcher/url_launcher.dart';

/// Sends outreach emails.
///
/// The MVP path is **`mailto:`** — it opens the user's own mail client with the
/// recipient, subject and body pre-filled, keeping a human in the loop and
/// requiring zero backend/infra. A transactional-provider path (SES/SendGrid/
/// Resend) with open/reply webhooks can be added behind this same interface
/// later without touching callers.
class EmailService {
  const EmailService();

  /// Opens the platform mail composer for [toEmail] with [subject]/[body]
  /// pre-filled. Returns true if a mail client could be launched.
  Future<bool> sendViaMailto({
    required String toEmail,
    required String subject,
    required String body,
  }) async {
    final uri = Uri(
      scheme: 'mailto',
      path: toEmail,
      query: _encodeQuery({'subject': subject, 'body': body}),
    );
    if (!await canLaunchUrl(uri)) return false;
    return launchUrl(uri);
  }

  /// `Uri`'s default query encoding turns spaces into `+`, which some mail
  /// clients mishandle in the body; encode manually with %20 instead.
  String _encodeQuery(Map<String, String> params) {
    return params.entries
        .map((e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }
}

