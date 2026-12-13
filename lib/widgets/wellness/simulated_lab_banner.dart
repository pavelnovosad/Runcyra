import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';

/// Clear in-screen indicator shown on wellness lab modules whose telemetry
/// currently uses educational simulation models rather than live hardware sensors.
class SimulatedLabBanner extends StatelessWidget {
  const SimulatedLabBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFF9F0A).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFFF9F0A).withValues(alpha: 0.4),
            width: 0.8,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.science_outlined,
                size: 16,
                color: Color(0xFFFF9F0A),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SIMULATION MODE'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFFFF9F0A),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Modeled telemetry for educational exploration — pair a live sensor for measured readings.'
                        .tr(context),
                    style: const TextStyle(
                      color: Color(0xFFE5E5EA),
                      fontSize: 11.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
