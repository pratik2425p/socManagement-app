import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_client/society_client.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/core.dart';
import '../../services/society_state.dart';
import 'accept_invitation_screen.dart';

/// Redesigned Member Invitations Engine & Code Generator (<280 lines)
class MemberInvitationsScreen extends StatefulWidget {
  final SocietyState state;
  final String initialFilter;
  final UserRole defaultRole;
  const MemberInvitationsScreen({
    super.key,
    required this.state,
    this.initialFilter = 'All',
    this.defaultRole = UserRole.resident,
  });

  @override
  State<MemberInvitationsScreen> createState() => _MemberInvitationsScreenState();
}

class _MemberInvitationsScreenState extends State<MemberInvitationsScreen> {
  late String _filter;

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    widget.state.refreshInvitations();
  }

  void _showGrantCaDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    int validDays = 15;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Grant CA / Auditor Access'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Give your Chartered Accountant time-bound read-only access to I&E, Balance Sheet, Tally XML & TDS.',
                  style: TextStyle(fontSize: 12),
                ),
                AppSpacing.vGapMd,
                AppTextField(
                  controller: nameCtrl,
                  label: 'CA / Auditor Name *',
                  hint: 'e.g. CA Rajesh Kulkarni',
                ),
                AppSpacing.vGapMd,
                AppTextField(
                  controller: phoneCtrl,
                  label: 'CA Mobile Number *',
                  hint: 'e.g. 9822334455',
                  keyboardType: TextInputType.phone,
                ),
                AppSpacing.vGapMd,
                DropdownButtonFormField<int>(
                  initialValue: validDays,
                  decoration: InputDecoration(
                    labelText: 'Access Validity',
                    border: OutlineInputBorder(borderRadius: AppRadii.borderMd),
                  ),
                  items: const [
                    DropdownMenuItem(value: 7, child: Text('7 Days')),
                    DropdownMenuItem(value: 15, child: Text('15 Days')),
                    DropdownMenuItem(value: 30, child: Text('30 Days')),
                    DropdownMenuItem(value: 90, child: Text('90 Days (Audit Quarter)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => validDays = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().length < 10) return;
                Navigator.pop(ctx);
                try {
                  final res = await widget.state.client.auth.grantCaAccess(
                    nameCtrl.text.trim(),
                    phoneCtrl.text.trim(),
                    validDays,
                  );
                  await widget.state.refreshUsers();
                  if (mounted) {
                    if (res.success) {
                      AppSnackbar.showSuccess(context, res.message ?? 'CA access granted!');
                    } else {
                      AppSnackbar.showError(context, res.message ?? 'Could not grant CA access.');
                    }
                  }
                } catch (e) {
                  if (mounted) AppSnackbar.showError(context, 'Failed: $e');
                }
              },
              child: const Text('Grant Access'),
            ),
          ],
        ),
      ),
    );
  }

  void _showBulkPasteDialog() {
    final pasteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bulk Paste from Excel / CSV'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste one member per line: Flat, Name, Phone (tab or comma separated).',
                style: TextStyle(fontSize: 12),
              ),
              AppSpacing.vGapMd,
              TextField(
                controller: pasteCtrl,
                maxLines: 6,
                decoration: InputDecoration(
                  hintText: 'A-101, Ramesh Kadam, 9822334455\nA-102, Priya Joshi, 9822334466',
                  border: OutlineInputBorder(borderRadius: AppRadii.borderMd),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final lines = pasteCtrl.text
                  .split('\n')
                  .map((l) => l.trim())
                  .where((l) => l.isNotEmpty)
                  .toList();
              Navigator.pop(ctx);
              int created = 0;
              for (final line in lines) {
                final parts = line.contains('\t')
                    ? line.split('\t')
                    : line.split(',');
                if (parts.length < 3) continue;
                final flat = parts[0].trim().toUpperCase();
                final name = parts[1].trim();
                final phone = parts[2].trim();
                if (flat.isEmpty || name.isEmpty || phone.length < 10) continue;
                final inv = await widget.state.sendInvitation(
                  flatNumber: flat,
                  inviteeName: name,
                  phone: phone,
                  role: widget.defaultRole,
                  occupancyType: widget.defaultRole == UserRole.committee
                      ? 'committee_member'
                      : 'owner',
                );
                if (inv != null) created++;
              }
              if (mounted) {
                AppSnackbar.showSuccess(context, 'Created $created invitation code(s)!');
              }
            },
            child: const Text('Generate Invites'),
          ),
        ],
      ),
    );
  }

  void _showSingleInviteDialog() {
    final flatCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    UserRole selectedRole = widget.defaultRole;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Create Member Invitation'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  controller: flatCtrl,
                  label: 'Flat Number *',
                  hint: 'e.g. A-301',
                  prefixIcon: const Icon(Icons.home_outlined, size: 20),
                ),
                AppSpacing.vGapMd,
                AppTextField(
                  controller: nameCtrl,
                  label: 'Member Full Name *',
                  hint: 'e.g. Ramesh Kadam',
                  prefixIcon: const Icon(Icons.person_outline, size: 20),
                ),
                AppSpacing.vGapMd,
                AppTextField(
                  controller: phoneCtrl,
                  label: 'Mobile Number *',
                  hint: 'e.g. 9822334455',
                  keyboardType: TextInputType.phone,
                  prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                ),
                AppSpacing.vGapMd,
                AppTextField(
                  controller: emailCtrl,
                  label: 'Email (Optional)',
                  hint: 'e.g. ramesh@gmail.com',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: const Icon(Icons.email_outlined, size: 20),
                ),
                AppSpacing.vGapMd,
                DropdownButtonFormField<UserRole>(
                  initialValue: selectedRole,
                  decoration: InputDecoration(
                    labelText: 'Assigned Role',
                    border: OutlineInputBorder(borderRadius: AppRadii.borderMd),
                  ),
                  items: const [
                    DropdownMenuItem(value: UserRole.resident, child: Text('Resident')),
                    DropdownMenuItem(value: UserRole.committee, child: Text('Committee member')),
                    DropdownMenuItem(value: UserRole.guard, child: Text('Security guard')),
                    DropdownMenuItem(value: UserRole.accountant, child: Text('Accountant')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedRole = val);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) return;

                final invite = await widget.state.sendInvitation(
                  flatNumber: flatCtrl.text.trim().isNotEmpty ? flatCtrl.text.trim().toUpperCase() : 'A-101',
                  inviteeName: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim().isNotEmpty ? emailCtrl.text.trim() : null,
                  role: selectedRole,
                  occupancyType: selectedRole == UserRole.committee ? 'committee_member' : 'owner',
                );

                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  if (invite != null) {
                    AppSnackbar.showSuccess(ctx, 'Invitation created! Code: ${invite.inviteCode}');
                  } else {
                    AppSnackbar.showError(ctx, 'Could not create invitation. Check details & try again.');
                  }
                }
              },
              child: const Text('Create Invitation'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final allInvites = state.invitations;
    final pendingCount = allInvites.where((i) => i.status == 'pending').length;
    final acceptedCount = allInvites.where((i) => i.status == 'accepted').length;

    final filteredInvites = allInvites.where((i) {
      if (_filter == 'Pending') return i.status == 'pending';
      if (_filter == 'Accepted') return i.status == 'accepted';
      if (_filter == 'Committee') {
        return i.occupancyType == 'committee_member' ||
            i.role == UserRole.committee ||
            i.role == UserRole.chairman;
      }
      if (_filter == 'Staff') return i.role == UserRole.guard || i.role == UserRole.accountant;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppAppBar(
        title: 'Invite members',
        subtitle: 'Onboard flat owners, tenants & committee members',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => state.refreshInvitations(),
          ),
          IconButton(
            icon: const Icon(Icons.phonelink_setup_rounded),
            tooltip: 'Test Join Flow',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (ctx) => AcceptInvitationScreen(state: state)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // KPI Stat Cards
            Row(
              children: [
                Expanded(
                  child: AppMetricTile(
                    title: 'Total Invites',
                    value: '${allInvites.length}',
                    icon: Icons.mail_outline_rounded,
                    accentColor: AppColors.primaryNavy,
                  ),
                ),
                AppSpacing.hGapSm,
                Expanded(
                  child: AppMetricTile(
                    title: 'Pending',
                    value: '$pendingCount',
                    icon: Icons.hourglass_top_rounded,
                    accentColor: AppColors.warning,
                  ),
                ),
                AppSpacing.hGapSm,
                Expanded(
                  child: AppMetricTile(
                    title: 'Joined',
                    value: '$acceptedCount',
                    icon: Icons.verified_user_rounded,
                    accentColor: AppColors.success,
                  ),
                ),
              ],
            ),
            AppSpacing.vGapLg,

            // Society-Wide WhatsApp Join Link + CA Access
            AppCard(
              color: AppColors.primaryContainer.withValues(alpha: 0.45),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.link_rounded, color: AppColors.primaryNavy, size: 20),
                      AppSpacing.hGapSm,
                      Expanded(
                        child: Text(
                          'Society Group Join Code: SOC-${state.currentSocietyId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Share once in your society WhatsApp group so flat owners can self-onboard.',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  AppSpacing.vGapSm,
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      AppButton.outline(
                        label: 'Copy Join Code',
                        icon: Icons.copy_rounded,
                        height: 34,
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: 'SOC-${state.currentSocietyId}'));
                          AppSnackbar.showSuccess(context, 'Copied SOC-${state.currentSocietyId}!');
                        },
                      ),
                      AppButton.secondary(
                        label: 'Share WhatsApp',
                        icon: Icons.share_rounded,
                        height: 34,
                        onPressed: () async {
                          final code = 'SOC-${state.currentSocietyId}';
                          final msg =
                              'Welcome to ${state.societyName} on SocietyOS!\n'
                              'Tap "Accept Invitation Code" in the app and enter Society Code: $code along with your Flat Number & Mobile Number.';
                          final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}');
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        },
                      ),
                      AppButton.outline(
                        label: 'CA Access',
                        icon: Icons.account_balance_outlined,
                        height: 34,
                        onPressed: _showGrantCaDialog,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AppSpacing.vGapMd,

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: AppButton.primary(
                    label: 'Add Invite',
                    icon: Icons.add_rounded,
                    onPressed: _showSingleInviteDialog,
                  ),
                ),
                AppSpacing.hGapSm,
                Expanded(
                  child: AppButton.outline(
                    label: 'Bulk Paste',
                    icon: Icons.table_rows_outlined,
                    onPressed: _showBulkPasteDialog,
                  ),
                ),
                AppSpacing.hGapSm,
                Expanded(
                  child: AppButton.secondary(
                    label: 'Test Code',
                    icon: Icons.vpn_key_rounded,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (ctx) => AcceptInvitationScreen(state: state)),
                    ),
                  ),
                ),
              ],
            ),
            AppSpacing.vGapLg,

            // Filter Chips Bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text('Filter: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  AppSpacing.hGapSm,
                  ...['All', 'Pending', 'Accepted', 'Committee', 'Staff'].map((f) {
                    final isSelected = _filter == f;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: isSelected,
                        selectedColor: AppColors.primaryContainer,
                        labelStyle: TextStyle(
                          color: isSelected ? AppColors.primaryNavy : AppColors.textSecondary(context),
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 12,
                        ),
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    );
                  }),
                ],
              ),
            ),
            AppSpacing.vGapMd,

            // Invitations List
            if (filteredInvites.isEmpty)
              const AppEmptyState(
                icon: Icons.mail_lock_outlined,
                title: 'No Invitations in Filter',
                message: 'Tap "+ Add Single Invite" to generate an onboarding code.',
              )
            else
              ...filteredInvites.map((inv) {
                final isAccepted = inv.status == 'accepted';
                final isDark = Theme.of(context).brightness == Brightness.dark;

                return AppCard(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  borderColor: isAccepted ? AppColors.successBorder : null,
                  color: isAccepted ? AppColors.successContainer.withValues(alpha: 0.18) : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AppAvatar(
                            name: inv.inviteeName,
                            radius: 20,
                            backgroundColor: isAccepted ? AppColors.success : AppColors.primaryNavy,
                          ),
                          AppSpacing.hGapMd,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  inv.inviteeName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Flat ${inv.flatNumber} • ${inv.phone}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context)),
                                ),
                              ],
                            ),
                          ),
                          AppSpacing.hGapSm,
                          AppStatusChip(
                            label: inv.status,
                            variant: isAccepted ? AppStatusVariant.success : AppStatusVariant.warning,
                          ),
                        ],
                      ),
                      AppSpacing.vGapSm,
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.surfaceElevatedDark : const Color(0xFFF1F5F9),
                              borderRadius: AppRadii.borderSm,
                            ),
                            child: Text(
                              'Code: ${inv.inviteCode}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                letterSpacing: 0.5,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                          ),
                          AppStatusChip(
                            label: inv.occupancyType == 'committee_member'
                                ? 'COMMITTEE'
                                : inv.role.name.toUpperCase(),
                            variant: inv.occupancyType == 'committee_member'
                                ? AppStatusVariant.info
                                : AppStatusVariant.neutral,
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppButton.text(
                                label: 'Copy',
                                icon: Icons.copy_rounded,
                                height: 32,
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: inv.inviteCode));
                                  AppSnackbar.showSuccess(context, 'Copied ${inv.inviteCode} to clipboard!');
                                },
                              ),
                              AppButton.text(
                                label: 'WhatsApp',
                                icon: Icons.share_rounded,
                                height: 32,
                                onPressed: () async {
                                  final msg =
                                      'Welcome to ${state.societyName}! '
                                      'Flat ${inv.flatNumber} is ready. '
                                      'Sign in with your mobile ${inv.phone} or use Invite Code: ${inv.inviteCode}.';
                                  final cleanPhone = inv.phone.replaceAll(RegExp(r'\D'), '');
                                  final waPhone = cleanPhone.length == 10 ? '91$cleanPhone' : cleanPhone;
                                  final uri = Uri.parse('https://wa.me/$waPhone?text=${Uri.encodeComponent(msg)}');
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            AppSpacing.vGapXxl,
          ],
        ),
      ),
    ),
  );
  }
}
