import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../localization/app_strings.dart';
import 'help_center_screen.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../widgets/cyra/semantic_heading.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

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
            'Terms of Service'.tr(),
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
                    'Terms of Service'.tr(),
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
              title: 'Acceptance of Terms'.tr(),
              body:
                  'By accessing or using RUNCYRA ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Description of Service'.tr(),
              body:
                  'RUNCYRA is an endurance fitness tracking application that allows users to log training activities, track performance metrics, analyze workouts, and sync data with third-party services like Strava.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'User Accounts'.tr(),
              body:
                  'To use certain features of the App, you may need to create an account. You are responsible for:\n\n• Maintaining the confidentiality of your login credentials\n• All activities that occur under your account\n• Notifying us immediately of any unauthorized use\n\nWe reserve the right to suspend or terminate accounts that violate these terms.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Acceptable Use'.tr(),
              body:
                  'You agree to use the App only for lawful purposes and in accordance with these Terms. You shall not:\n\n• Use the App in any way that violates applicable laws\n• Attempt to gain unauthorized access to any systems\n• Interfere with or disrupt the App or servers\n• Transmit any harmful code or malicious content\n• Impersonate any person or entity'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Data and Accuracy'.tr(),
              body:
                  'The App provides fitness tracking and analytics tools. While we strive to ensure data accuracy, we cannot guarantee the precision of all measurements (heart rate, pace, distance, elevation, etc.). Use the data as a reference tool, not as medical or professional advice.\n\nConsult with qualified professionals for training programs, health assessments, or any medical concerns.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Third-Party Integrations'.tr(),
              body:
                  'The App may integrate with third-party services like Strava. Your use of these services is subject to their respective terms and privacy policies. We are not responsible for the content, practices, or availability of any third-party services.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Intellectual Property'.tr(),
              body:
                  'The App and its original content, features, and functionality are owned by RUNCYRA and are protected by international copyright, trademark, and other intellectual property laws. You retain ownership of any data you submit to the App.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Limitation of Liability'.tr(),
              body:
                  'To the maximum extent permitted by law, RUNCYRA shall not be liable for any indirect, incidental, special, consequential, or punitive damages, or any loss of profits or revenues, or loss of data arising out of your use or inability to use the App.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Changes to Terms'.tr(),
              body:
                  'We reserve the right to modify these Terms at any time. We will notify you of significant changes by posting the updated terms in the App. Your continued use of the App after such modifications constitutes your acceptance of the modified terms.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Termination'.tr(),
              body:
                  'We may terminate or suspend your access to the App immediately, without prior notice, for any reason, including breach of these Terms. Upon termination, your right to use the App will cease.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Governing Law'.tr(),
              body:
                  'These Terms shall be governed by and construed in accordance with applicable laws, without regard to its conflict of law provisions.'
                      .tr(),
            ),
            _buildSectionCard(
              title: 'Contact Us'.tr(),
              body:
                  'If you have any questions about these Terms of Service, please contact us through the app or email us at support@runcyra.com.'
                      .tr(),
              footer: _buildSupportEmailLink(context),
            ),
          ],
        ),
      ),
    );
  }
}
