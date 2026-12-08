import 'package:flutter/material.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';
import '../../audit/audit_trail_screen.dart';
import '../../audit/society_reports_screen.dart';
import '../../onboarding/member_invitations_screen.dart';
import '../../onboarding/society_setup_wizard_screen.dart';
import 'modals/broadcast_notice_modal.dart';
import 'modals/manage_guards_modal.dart';
import 'modals/request_voucher_modal.dart';
import 'widgets/chairman_kpi_grid.dart';
import 'widgets/chairman_voucher_queue.dart';

/// Chairman / committee home. Polls and documents live in their own tabs.
class ChairmanDashboard extends StatelessWidget {
  final SocietyState state;
  const ChairmanDashboard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => state.fetchInitialData(),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: AppSpacing.screenPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChairmanKpiGrid(state: state),
            AppSpacing.vGapLg,
            SocietyFinanceOverviewCard(state: state),
            AppSpacing.vGapLg,
            Row(
              children: [
                Expanded(
                  child: AppButton.secondary(
                    label: 'Post notice',
                    icon: Icons.campaign_outlined,
                    onPressed: () => showBroadcastNoticeModal(context, state),
                  ),
                ),
                AppSpacing.hGapSm,
                Expanded(
                  child: AppButton.outline(
                    label: 'New expense',
                    icon: Icons.receipt_outlined,
                    onPressed: () => showRequestVoucherModal(context, state),
                  ),
                ),
              ],
            ),
            AppSpacing.vGapXl,
            const AppSectionHeader(title: 'Expenses to approve'),
            AppSpacing.vGapSm,
            ChairmanVoucherQueue(state: state),
            AppSpacing.vGapXl,
            const AppSectionHeader(title: 'Manage society'),
            AppSpacing.vGapSm,
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _buildToolRow(
                    context,
                    title: 'Society setup',
                    subtitle: 'Wings, flats, staff and members',
                    icon: Icons.apartment_outlined,
                    screen: SocietySetupWizardScreen(state: state),
                  ),
                  const Divider(height: 1),
                  _buildToolRow(
                    context,
                    title: 'Invite members',
                    subtitle: 'Send invite codes to residents',
                    icon: Icons.person_add_alt_outlined,
                    screen: MemberInvitationsScreen(state: state),
                  ),
                  if (state.isModuleEnabled('gateBell')) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.shield_outlined, color: AppColors.textSecondary(context)),
                      title: const Text('Security guards', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: const Text('Create & manage Guard App accounts', style: TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showManageGuardsModal(context, state),
                    ),
                  ],
                  const Divider(height: 1),
                  _buildToolRow(
                    context,
                    title: 'Financial & defaulter reports',
                    subtitle: 'Collections, expenses, defaulters & CSV export',
                    icon: Icons.bar_chart_rounded,
                    screen: SocietyReportsScreen(state: state),
                  ),
                  const Divider(height: 1),
                  _buildToolRow(
                    context,
                    title: 'Activity log',
                    subtitle: 'Payments, approvals and gate entries',
                    icon: Icons.history_rounded,
                    screen: AuditTrailScreen(state: state),
                  ),
                ],
              ),
            ),
            AppSpacing.vGapXxl,
          ],
        ),
      ),
    );
  }

  Widget _buildToolRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget screen,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.textSecondary(context)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => screen)),
    );
  }
}
