import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';

/// Financial Position & Balance Cards for Society Accountant (Responsive Web/Mobile)
class AccountantBalanceSummary extends StatelessWidget {
  final SocietyState state;
  const AccountantBalanceSummary({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paidBills = state.bills.where((b) => b.status == BillStatus.paid).toList();
    final totalCollections = paidBills.fold(0.0, (sum, b) => sum + b.amount + b.lateFee);

    final unpaidBills = state.bills.where((b) => b.status == BillStatus.unpaid).toList();
    final totalUnpaid = unpaidBills.fold(0.0, (sum, b) => sum + b.amount + b.lateFee);

    final approvedVouchers = state.vouchers
        .where((v) => v.status == VoucherStatus.approved || v.status == VoucherStatus.postedToLedger)
        .toList();
    final totalExpenses = approvedVouchers.fold(0.0, (sum, v) => sum + v.amount);
    final netBalance = totalCollections - totalExpenses;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 840;
        final crossAxisCount = isDesktop ? 4 : 2;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
        final tileHeight = (isDesktop ? 132.0 : 136.0) * textScale;

        final tiles = <Widget>[
          AppMetricTile(
            title: 'Net Treasury Balance',
            value: AppCurrencyFormatter.format(netBalance),
            subtitle: netBalance >= 0 ? 'Available Surplus' : 'Treasury Deficit',
            icon: Icons.account_balance_rounded,
            accentColor: isDark ? const Color(0xFF60A5FA) : AppColors.primaryNavy,
          ),
          AppMetricTile(
            title: 'Approved Expenses',
            value: AppCurrencyFormatter.format(totalExpenses),
            subtitle: '${approvedVouchers.length} Vouchers Approved',
            icon: Icons.payments_rounded,
            accentColor: AppColors.accentTeal,
          ),
          AppMetricTile(
            title: 'Total Collections',
            value: AppCurrencyFormatter.format(totalCollections),
            valueWidget: AnimatedCountUp.currency(
              endValue: totalCollections,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary(context),
              ),
            ),
            subtitle: '${paidBills.length} Invoices Settled',
            icon: Icons.arrow_downward_rounded,
            accentColor: AppColors.success,
          ),
          AppMetricTile(
            title: 'Outstanding Dues',
            value: AppCurrencyFormatter.format(totalUnpaid),
            valueWidget: AnimatedCountUp.currency(
              endValue: totalUnpaid,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: totalUnpaid > 0 ? AppColors.error : AppColors.success,
              ),
            ),
            subtitle: '${unpaidBills.length} Pending Bills',
            icon: Icons.pending_actions_rounded,
            accentColor: totalUnpaid > 0 ? AppColors.error : AppColors.success,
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
    );
  }
}
