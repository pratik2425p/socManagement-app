import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../../core/core.dart';

class SaasMetricsGrid extends StatelessWidget {
  final SaasMetricSummary metrics;

  const SaasMetricsGrid({
    super.key,
    required this.metrics,
  });

  @override
  Widget build(BuildContext context) {
    final valueStyle = TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
      color: AppColors.textPrimary(context),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 500;
        final thirdWidth = (constraints.maxWidth - (AppSpacing.sm * 2)) / 3;
        final halfWidth = (constraints.maxWidth - AppSpacing.sm) / 2;

        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            SizedBox(
              width: isWide ? thirdWidth : constraints.maxWidth,
              child: AppMetricTile(
                title: 'Monthly revenue',
                value: AppCurrencyFormatter.format(metrics.monthlyRecurringRevenue),
                valueWidget: AnimatedCountUp.currency(
                  endValue: metrics.monthlyRecurringRevenue,
                  style: valueStyle,
                ),
                icon: Icons.currency_rupee_rounded,
                accentColor: AppColors.success,
              ),
            ),
            SizedBox(
              width: isWide ? thirdWidth : halfWidth,
              child: AppMetricTile(
                title: 'Societies',
                value: '${metrics.totalSocieties}',
                valueWidget: AnimatedCountUp(
                  endValue: metrics.totalSocieties.toDouble(),
                  decimalPlaces: 0,
                  style: valueStyle,
                ),
                subtitle: metrics.trialSocieties > 0 ? '${metrics.trialSocieties} on trial' : null,
                icon: Icons.apartment_rounded,
                accentColor: AppColors.accentTeal,
              ),
            ),
            SizedBox(
              width: isWide ? thirdWidth : halfWidth,
              child: AppMetricTile(
                title: 'Flats',
                value: '${metrics.totalManagedFlats}',
                valueWidget: AnimatedCountUp(
                  endValue: metrics.totalManagedFlats.toDouble(),
                  decimalPlaces: 0,
                  style: valueStyle,
                ),
                icon: Icons.door_front_door_outlined,
                accentColor: AppColors.primaryNavy,
              ),
            ),
          ],
        );
      },
    );
  }
}
