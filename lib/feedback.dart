import 'package:url_launcher/url_launcher.dart';

/// Set at build time, so they never sit in the committed code:
/// flutter run --dart-define-from-file=config.json
const feedbackEmail = String.fromEnvironment('FEEDBACK_EMAIL');

/// Digits only, country code first, no "+" or spaces.
const feedbackWhatsApp = String.fromEnvironment('FEEDBACK_WHATSAPP');

bool get hasFeedbackEmail => feedbackEmail.isNotEmpty;
bool get hasFeedbackWhatsApp => feedbackWhatsApp.isNotEmpty;

const _intro = 'Hi, I am using the Nibble app and here is my feedback:\n\n';

Future<bool> sendFeedbackByEmail() {
  final uri = Uri.parse(
    'mailto:$feedbackEmail'
    '?subject=${Uri.encodeComponent('Nibble feedback')}'
    '&body=${Uri.encodeComponent(_intro)}',
  );
  return launchUrl(uri);
}

Future<bool> sendFeedbackByWhatsApp() {
  final uri = Uri.parse(
    'https://wa.me/$feedbackWhatsApp?text=${Uri.encodeComponent(_intro)}',
  );
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
