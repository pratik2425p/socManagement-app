import 'package:flutter/material.dart';
import '../../core/core.dart';
import '../../services/society_state.dart';
import '../saas/widgets/saas_metrics_grid.dart';
import '../saas/widgets/saas_subscription_card.dart';
import '../saas/modals/onboard_society_sheet.dart';

class SaasAdminDashboard extends StatelessWidget {
  final SocietyState state;
  const SaasAdminDashboard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => state.loadSocieties(),
      child: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SaasMetricsGrid(metrics: state.saasMetrics),
              AppSpacing.vGapLg,
              AppButton(
                label: 'Add society',
                icon: Icons.add_rounded,
                variant: AppButtonVariant.primary,
                isFullWidth: true,
                onPressed: () => OnboardSocietySheet.show(context, state),
              ),
              AppSpacing.vGapXl,
              const AppSectionHeader(title: 'Recently added'),
              AppSpacing.vGapSm,
              if (state.subscriptions.isEmpty)
                const AppEmptyState(
                  icon: Icons.apartment_outlined,
                  title: 'No societies yet',
                  message: 'Societies you add will show up here.',
                )
              else
                ...state.subscriptions.take(5).map(
                      (sub) => SaasSubscriptionCard(subscription: sub),
                    ),
              AppSpacing.vGapXl,
            ],
          ),
        ),
      ),
    );
  }
}
