import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants.dart';

class PublicLinkUtils {
  static Future<void> openMap(BuildContext context) async {
    await launchUrlString(
      context,
      AppConstants.mapsUrl,
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<void> openInstagram(BuildContext context) async {
    await launchUrlString(
      context,
      AppConstants.instagramUrl,
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<void> openFacebook(BuildContext context) async {
    await launchUrlString(
      context,
      AppConstants.facebookUrl,
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<void> callPhone(BuildContext context, [String? phone]) async {
    final number = phone ?? AppConstants.contactPhone;
    final cleanNumber = number.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri.parse('tel:$cleanNumber');
    await _launchUriSafely(context, uri);
  }

  static Future<void> openWhatsApp(BuildContext context, [String? phone]) async {
    final number = phone ?? AppConstants.contactPhone;
    final cleanNumber = number.replaceAll(RegExp(r'[^\d]'), '');
    final url = 'https://wa.me/$cleanNumber?text=Assalamu%20Alaikum,%20I%20would%20like%20to%20inquire%20about%20Masjid%20Al%20Fatah%20Integrated%20Dars.';
    await launchUrlString(
      context,
      url,
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<void> sendEmail(BuildContext context, [String? email]) async {
    final targetEmail = email ?? AppConstants.contactEmail;
    final uri = Uri(
      scheme: 'mailto',
      path: targetEmail,
      queryParameters: {
        'subject': 'Inquiry: Masjid Al Fatah Integrated Dars',
      },
    );
    await _launchUriSafely(context, uri);
  }

  static Future<void> launchUrlString(
    BuildContext context,
    String urlString, {
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    try {
      final uri = Uri.parse(urlString);
      final ok = await launchUrl(uri, mode: mode);
      if (!ok && context.mounted) {
        _showErrorSnackBar(context, 'Could not open link: $urlString');
      }
    } catch (e) {
      if (context.mounted) {
        _showErrorSnackBar(context, 'Unable to open link. Please try again.');
      }
    }
  }

  static Future<void> _launchUriSafely(BuildContext context, Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        _showErrorSnackBar(context, 'Action not supported on this device: $uri');
      }
    } catch (e) {
      if (context.mounted) {
        _showErrorSnackBar(context, 'Unable to perform action. Please try again.');
      }
    }
  }

  static void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.black87,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
