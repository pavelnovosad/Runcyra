import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../localization/app_strings.dart';
import '../../widgets/cyra/semantic_heading.dart';
import 'help_center_screen.dart';
import '../../widgets/cyra/cyra_route_title.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _inkTertiary = Color(0xFF8E8E93);

  static const TextStyle _headingStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: _inkPrimary,
    letterSpacing: -0.2,
  );

  static const TextStyle _bodyStyle = TextStyle(
    fontSize: 14,
    height: 1.55,
    color: _inkSecondary,
  );

  static const String _supportEmail = 'support@runcyra.com';

  Widget _buildSectionCard({
    required String title,
    required String body,
    Widget? footer,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SemanticHeading(level: 2, child: Text(title, style: _headingStyle)),
          const SizedBox(height: 8),
          Text(body, style: _bodyStyle),
          if (footer != null) ...[const SizedBox(height: 12), footer],
        ],
      ),
    );
  }

  Widget _buildSupportEmailLink(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          link: true,
          label: 'Send support email to {email}'.trWith({
            'email': _supportEmail,
          }, context),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => launchUrl(
              Uri(scheme: 'mailto', path: _supportEmail),
              mode: LaunchMode.externalApplication,
            ),
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.mail_outline_rounded,
                      size: 16,
                      color: Color(0xFF0056CC),
                    ),
                    SizedBox(width: 6),
                    Text(
                      _supportEmail,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0056CC),
                        decoration: TextDecoration.underline,
                        decorationColor: Color(0xFF0056CC),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              cyraPageRoute<void>(
                routeName: '/help_center_screen',
                title: 'Help Center',
                builder: (_) => const HelpCenterScreen(),
              ),
            );
          },
          icon: const Icon(Icons.help_outline_rounded, size: 16),
          label: Text('Help Center'.tr(context)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgGrouped,
      appBar: AppBar(
        backgroundColor: _bgGrouped,
        foregroundColor: _inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Privacy Policy'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Privacy Policy'.tr(),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: _inkPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Last updated: April 2026'.tr(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: _inkTertiary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              title: 'Introduction'.tr(),
              body:
                  'RUNCYRA ("we", "our", or "us") is committed to protecting your privacy. This Privacy Policy explains how we collect, use, disclose, and safeguard your information when you use our endurance fitness application.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Information We Collect'.tr(),
              body:
                  'We collect information you provide directly to us, such as:\n\n• Account information (name, email, profile picture)\n• Training data (activities, routes, heart rate, pace, elevation)\n• Equipment information (shoes, bikes)\n• Personal records and achievements\n\nWe also collect data from connected services like Strava, including your activities and performance metrics.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'How We Use Your Information'.tr(),
              body:
                  'We use the information we collect to:\n\n• Provide, maintain, and improve our services\n• Track your training progress and performance\n• Calculate training zones, streaks, and achievements\n• Sync data with connected third-party services\n• Send you notifications about your training\n• Ensure data accuracy and security'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Data Storage and Security'.tr(),
              body:
                  'Your data is stored securely using industry-standard encryption. We use AWS Serverless as our backend service provider, which maintains appropriate security certifications and protocols.\n\nYou can export or delete your data at any time through the app settings.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Third-Party Services'.tr(),
              body:
                  'We may integrate with third-party services like Strava. These services have their own privacy policies, and we encourage you to review them. We are not responsible for the privacy practices of any third-party services.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Your Rights'.tr(),
              body:
                  'You have the right to:\n\n• Access your personal data\n• Correct inaccurate data\n• Delete your account and data\n• Export your data in a portable format\n• Opt out of certain data collection\n\nTo exercise these rights, please contact us through the app.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Changes to This Policy'.tr(),
              body:
                  'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new policy in the app and updating the "Last updated" date.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Contact Us'.tr(),
              body:
                  'If you have any questions about this Privacy Policy, please contact us through the app or email us at support@runcyra.com.'
                      .tr(),
              footer: _buildSupportEmailLink(context),
            ),
          ],
        ),
      ),
    );
  }
}
