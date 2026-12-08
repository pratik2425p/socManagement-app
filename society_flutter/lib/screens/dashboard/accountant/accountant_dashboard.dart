import 'package:flutter/material.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';
import 'widgets/accountant_approved_vouchers.dart';
import 'widgets/accountant_balance_summary.dart';
import 'widgets/accountant_billing_and_upi_section.dart';
import 'widgets/accountant_general_ledger_view.dart';

/// Accountant home: balances and approved vouchers waiting to be posted.
class AccountantDashboard extends StatelessWidget {
  final SocietyState state;
  const AccountantDashboard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => state.fetchInitialData(),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: AppSpacing.screenPadding,
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppSectionHeader(title: 'Balances', padding: EdgeInsets.zero),
              AppSpacing.vGapSm,
              AccountantBalanceSummary(state: state),
              AppSpacing.vGapXl,
              AccountantBillingAndUpiSection(state: state),
              AppSpacing.vGapXl,
              const AppSectionHeader(
                title: 'Ready to post',
                subtitle: 'Approved by the chairman',
              ),
              AppSpacing.vGapSm,
              AccountantApprovedVouchers(state: state),
              AppSpacing.vGapXxl,
            ],
          ),
        ),
      ),
    );
  }
}

/// Full general ledger, shown as its own tab for accountants.
class AccountantLedgerScreen extends StatelessWidget {
  final SocietyState state;
  const AccountantLedgerScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppAppBar(title: 'Ledger'),
      body: RefreshIndicator(
        onRefresh: () => state.fetchInitialData(),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: AppSpacing.screenPadding,
          child: ResponsiveContainer(
            child: AccountantGeneralLedgerView(state: state),
          ),
        ),
      ),
    );
  }
}
