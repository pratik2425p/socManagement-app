import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';

void showManageGuardsModal(BuildContext context, SocietyState state) {
  AppBottomSheet.show(
    context: context,
    title: 'Security Guards',
    subtitle: 'Create & manage guard accounts for the Gatehouse App',
    child: _ManageGuardsContent(state: state),
  );
}

class _ManageGuardsContent extends StatefulWidget {
  final SocietyState state;
  const _ManageGuardsContent({required this.state});

  @override
  State<_ManageGuardsContent> createState() => _ManageGuardsContentState();
}

class _ManageGuardsContentState extends State<_ManageGuardsContent> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _gateCtrl = TextEditingController(text: 'Main Gate');
  bool _isAdding = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _gateCtrl.dispose();
    super.dispose();
  }

  Future<void> _addGuard() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final gate = _gateCtrl.text.trim().isNotEmpty ? _gateCtrl.text.trim() : 'Main Gate';

    if (name.isEmpty || phone.length < 10) {
      AppSnackbar.showError(context, 'Enter guard name and 10-digit mobile number.');
      return;
    }

    setState(() => _isAdding = true);
    final created = await widget.state.createNewUser(
      fullName: name,
      phone: phone,
      email: '',
      role: UserRole.guard,
      flatNumber: gate,
      makeActive: false,
    );
    if (!mounted) return;
    setState(() => _isAdding = false);

    if (created != null) {
      _nameCtrl.clear();
      _phoneCtrl.clear();
      AppSnackbar.showSuccess(context, 'Guard "$name" created! They can now sign in on the Guard App.');
    } else {
      AppSnackbar.showError(context, 'Could not create guard account.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final guards = widget.state.users.where((u) => u.role == UserRole.guard).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Add New Guard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              AppSpacing.vGapMd,
              AppTextField(
                controller: _nameCtrl,
                label: 'Guard Full Name *',
                hint: 'e.g. Bahadur Singh',
                prefixIcon: const Icon(Icons.shield_outlined, size: 20),
              ),
              AppSpacing.vGapMd,
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: AppTextField(
                      controller: _phoneCtrl,
                      label: 'Mobile Number *',
                      hint: '10-digit number',
                      keyboardType: TextInputType.phone,
                      prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                    ),
                  ),
                  AppSpacing.hGapMd,
                  Expanded(
                    flex: 1,
                    child: AppTextField(
                      controller: _gateCtrl,
                      label: 'Gate',
                      hint: 'Main Gate',
                    ),
                  ),
                ],
              ),
              AppSpacing.vGapMd,
              AppButton.primary(
                label: 'Create Guard Account',
                icon: Icons.person_add_alt_1_rounded,
                isLoading: _isAdding,
                isFullWidth: true,
                onPressed: _isAdding ? null : _addGuard,
              ),
            ],
          ),
        ),
        AppSpacing.vGapLg,
        Text(
          'Active Guards (${guards.length})',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        AppSpacing.vGapSm,
        if (guards.isEmpty)
          const AppEmptyState(
            icon: Icons.shield_outlined,
            title: 'No Guards Added Yet',
            message: 'Create a guard account above so they can sign in on the Guard App.',
          )
        else
          ...guards.map((g) => AppCard(
                margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    AppAvatar(name: g.fullName, radius: 18),
                    AppSpacing.hGapMd,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.fullName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          Text(
                            '${g.flatNumber ?? "Gate"} • ${g.phone}',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context)),
                          ),
                        ],
                      ),
                    ),
                    AppStatusChip(
                      label: g.status.toUpperCase(),
                      variant: g.status == 'active' ? AppStatusVariant.success : AppStatusVariant.warning,
                    ),
                  ],
                ),
              )),
      ],
    );
  }
}
