import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';

/// Chairman Executive KPI Metrics Grid with Responsive Desktop & Mobile Layout
class ChairmanKpiGrid extends StatelessWidget {
  final SocietyState state;
  const ChairmanKpiGrid({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paidBills = state.bills.where((b) => b.status == BillStatus.paid).toList();
    final totalCollected = paidBills.fold(0.0, (sum, b) => sum + b.amount);

    final openComplaints = state.complaints.where((c) => c.status != ComplaintStatus.resolved).length;
    final pendingVouchers = state.vouchers.where((v) => v.status == VoucherStatus.pendingApproval).length;

    // Compute real 6-month collection trend from paid bills
    final now = DateTime.now();
    final monthlyTotals = List<double>.generate(6, (idx) {
      final monthDate = DateTime(now.year, now.month - (5 - idx), 1);
      return paidBills
          .where((b) => b.dueDate.year == monthDate.year && b.dueDate.month == monthDate.month)
          .fold<double>(0.0, (sum, b) => sum + b.amount);
    });
    final hasTrendData = monthlyTotals.any((v) => v > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 840;
            final crossAxisCount = isDesktop ? 4 : 2;
            final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
            final tileHeight = (isDesktop ? 132.0 : 136.0) * textScale;

            final tiles = <Widget>[
              AppMetricTile(
                title: 'Total Collections',
                value: '₹${totalCollected.toStringAsFixed(0)}',
                subtitle: '${paidBills.length} bills settled',
                icon: Icons.account_balance_wallet_rounded,
                accentColor: AppColors.success,
              ),
              AppMetricTile(
                title: 'Society Flats',
                value: '${state.flats.isNotEmpty ? state.flats.length : (state.currentSociety?.totalFlats ?? 0)}',
                subtitle: 'Active Registered Units',
                icon: Icons.apartment_rounded,
                accentColor: isDark ? const Color(0xFF60A5FA) : AppColors.primaryNavy,
              ),
              AppMetricTile(
                title: 'Open Complaints',
                value: '$openComplaints',
                subtitle: 'Requiring Attention',
                icon: Icons.support_agent_rounded,
                accentColor: openComplaints > 0 ? AppColors.warning : AppColors.success,
              ),
              AppMetricTile(
                title: 'Pending Vouchers',
                value: '$pendingVouchers',
                subtitle: 'Awaiting Your Approval',
                icon: Icons.rule_folder_rounded,
                accentColor: pendingVouchers > 0 ? AppColors.error : AppColors.success,
              ),
            ];

            return GridView.builder(
              itemCount: tiles.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisExtent: tileHeight,
              ),
              itemBuilder: (_, index) => tiles[index],
            );
          },
        ),
        AppSpacing.vGapSm,
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Collections Trend (Past 6 Months)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    hasTrendData ? '${paidBills.length} paid' : 'No collections yet',
                    style: TextStyle(
                      fontSize: 11,
                      color: hasTrendData ? AppColors.success : AppColors.textSecondary(context),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              AppSpacing.vGapSm,
              SparklineChart(
                data: monthlyTotals,
                lineColor: AppColors.accentTeal,
                height: 42,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
