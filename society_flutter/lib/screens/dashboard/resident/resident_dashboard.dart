import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';
import 'modals/digital_gate_pass_modal.dart';
import 'modals/emergency_sos_modal.dart';
import 'modals/pre_approve_visitor_modal.dart';
import 'modals/raise_complaint_modal.dart';
import 'widgets/resident_dues_card.dart';
import 'widgets/resident_gate_pass_card.dart';
import 'widgets/resident_greeting_card.dart';
import 'widgets/resident_pending_approvals.dart';
import 'widgets/resident_quick_actions.dart';

String _visitorStatusLabel(VisitorStatus status) => switch (status) {
      VisitorStatus.expected => 'Expected',
      VisitorStatus.waitingApproval => 'Waiting',
      VisitorStatus.approved => 'Approved',
      VisitorStatus.inside => 'Inside',
      VisitorStatus.exited => 'Left',
      VisitorStatus.rejected => 'Denied',
    };

String _complaintStatusLabel(ComplaintStatus status) => switch (status) {
      ComplaintStatus.open => 'Open',
      ComplaintStatus.inProgress => 'In progress',
      ComplaintStatus.resolved => 'Resolved',
      ComplaintStatus.closed => 'Closed',
    };

class ResidentDashboard extends StatelessWidget {
  final SocietyState state;
  const ResidentDashboard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final myVisitors = state.visitors.where((v) => v.flatNumber == state.currentFlat).toList();
    final myComplaints = state.complaints.where((c) => c.flatNumber == state.currentFlat).toList();
    final activeSos = state.activeSosAlerts;

    return RefreshIndicator(
      onRefresh: () => state.fetchInitialData(),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: AppSpacing.screenPadding,
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // 1. Greeting & Flat Banner
            ResidentGreetingCard(state: state),
            AppSpacing.vGapMd,

            // 2. Active SOS Siren Banner (if triggered)
            if (activeSos.isNotEmpty) ...[
              AppCard(
                color: AppColors.errorContainer,
                borderColor: AppColors.errorBorder,
                child: Row(
                  children: [
                    const PulseDot.sos(size: 10),
                    AppSpacing.hGapSm,
                    const Icon(Icons.emergency_rounded, color: AppColors.error, size: 28),
                    AppSpacing.hGapMd,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Emergency at flat ${activeSos.first.flatNumber}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.errorDark),
                          ),
                          const Text(
                            'Security has been alerted',
                            style: TextStyle(fontSize: 11, color: AppColors.errorDark),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.vGapMd,
            ],

            // 3. Pending Gate Bell Approvals
            ResidentPendingApprovals(state: state),

            // 4. Maintenance Dues Hero Card
            AppSpacing.vGapLg,
            ResidentDuesCard(state: state),
            AppSpacing.vGapMd,

            // 4b. Dynamic Gate Pass (QR)
            ResidentGatePassCard(state: state),
            AppSpacing.vGapLg,
            SocietyFinanceOverviewCard(state: state),
            AppSpacing.vGapXl,

            // 5. Quick Actions 2x3 Grid
            ResidentQuickActions(state: state),
            AppSpacing.vGapXl,

            // 6. Recent Visitors
            AppSectionHeader(
              title: 'My visitors',
              actionLabel: 'Invite guest',
              onAction: () => showPreApproveVisitorModal(context, state),
            ),
            AppSpacing.vGapSm,
            if (myVisitors.isEmpty)
              const AppEmptyState(
                icon: Icons.person_off_outlined,
                title: 'No visitors yet',
                message: 'Invite a guest to give them a gate code.',
              )
            else
              ...myVisitors.take(4).map((v) {
                return AppCard(
                  onTap: () => showDigitalGatePassModal(context, v),
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.primaryNavy.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person_pin_rounded, color: AppColors.primaryNavy, size: 20),
                      ),
                      AppSpacing.hGapMd,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v.visitorName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 2),
                            Text(
                              v.passcode != null ? 'Code ${v.passcode} · ${v.purpose}' : v.purpose,
                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      AppStatusChip(
                        label: _visitorStatusLabel(v.status),
                        variant: v.status == VisitorStatus.inside
                            ? AppStatusVariant.success
                            : (v.status == VisitorStatus.waitingApproval
                                ? AppStatusVariant.warning
                                : AppStatusVariant.neutral),
                      ),
                    ],
                  ),
                );
              }),
            AppSpacing.vGapXl,

            // 7. Society Circulars & Notices
            const AppSectionHeader(title: 'Notices'),
            AppSpacing.vGapSm,
            Builder(builder: (context) {
              final visibleNotices = state.notices.where((n) {
                final match = RegExp(r'^\[FLATS:\s*([^\]]+)\]').firstMatch(n.content);
                if (match == null) return true;
                final flats = match.group(1)!.split(',').map((e) => e.trim().toUpperCase()).toSet();
                return flats.contains(state.currentFlat.toUpperCase());
              }).toList();

              if (visibleNotices.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notices',
                  message: 'Notices from the committee will show up here.',
                );
              }
              return Column(
                children: visibleNotices.take(4).map((notice) {
                  final isUrgent = notice.priority.toLowerCase() == 'urgent';
                  final cleanBody = notice.content.replaceFirst(RegExp(r'^\[FLATS:\s*[^\]]+\]\s*'), '');
                  return AppCard(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    borderColor: isUrgent ? AppColors.warningBorder : null,
                    color: isUrgent ? AppColors.warningContainer : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                notice.title,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isUrgent) const AppStatusChip.warning(label: 'Urgent'),
                          ],
                        ),
                        AppSpacing.vGapXs,
                        Text(
                          cleanBody,
                          style: const TextStyle(fontSize: 12, height: 1.4),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${notice.postedByName} · ${notice.postedAt.day}/${notice.postedAt.month}/${notice.postedAt.year}',
                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            }),
            AppSpacing.vGapXl,

            // 8. My Raised Complaints
            AppSectionHeader(
              title: 'My complaints',
              actionLabel: 'New complaint',
              onAction: () => showRaiseComplaintModal(context, state),
            ),
            AppSpacing.vGapSm,
            if (myComplaints.isEmpty)
              const AppEmptyState(
                icon: Icons.support_agent_rounded,
                title: 'No complaints',
                message: 'Something not working? Let the society office know.',
              )
            else
              ...myComplaints.take(3).map((c) {
                return AppCard(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 2),
                            Text(c.category, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          ],
                        ),
                      ),
                      AppStatusChip(
                        label: _complaintStatusLabel(c.status),
                        variant: c.status == ComplaintStatus.resolved
                            ? AppStatusVariant.success
                            : AppStatusVariant.warning,
                      ),
                    ],
                  ),
                );
              }),
            AppSpacing.vGapXl,

            // 9. Emergency SOS Trigger Button
            if (state.isModuleEnabled('sos'))
              AppButton.destructive(
                label: 'Emergency SOS',
                icon: Icons.emergency_rounded,
                isFullWidth: true,
                onPressed: () => showEmergencySosModal(context, state),
              ),
            AppSpacing.vGapXxl,
          ],
        ),
      ),
    ),
  );
  }
}
