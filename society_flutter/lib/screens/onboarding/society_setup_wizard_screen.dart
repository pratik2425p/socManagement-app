import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../core/core.dart';
import '../../services/society_state.dart';
import 'member_invitations_screen.dart';
import 'wizard_steps/step1_profile.dart';
import 'wizard_steps/step2_wings_flats.dart';
import 'wizard_steps/step3_staff.dart';
import 'wizard_steps/step4_owner_import.dart';
import 'wizard_steps/step5_finance.dart';
import 'wizard_steps/step6_review.dart';

/// Society Setup & Onboarding Wizard
class SocietySetupWizardScreen extends StatefulWidget {
  final SocietyState state;
  const SocietySetupWizardScreen({super.key, required this.state});

  @override
  State<SocietySetupWizardScreen> createState() => _SocietySetupWizardScreenState();
}

class _SocietySetupWizardScreenState extends State<SocietySetupWizardScreen> {
  int _currentStep = 0;
  bool _isSaving = false;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _pinCtrl;

  final _wingNameCtrl = TextEditingController(text: 'Wing A');
  final _floorsCtrl = TextEditingController();
  final _totalFlatsCtrl = TextEditingController();
  final List<({String flatNumber, int floor})> _generatedFlats = [];

  final _guardNameCtrl = TextEditingController();
  final _guardPhoneCtrl = TextEditingController();
  final _accountantNameCtrl = TextEditingController();
  final _accountantPhoneCtrl = TextEditingController();

  final List<ManualOwnerEntry> _owners = [];

  String _billingMode = 'bhk';
  final _bhk1Ctrl = TextEditingController();
  final _bhk2Ctrl = TextEditingController();
  final _bhk3Ctrl = TextEditingController();
  final _perSqFtCtrl = TextEditingController();
  final _dueDayCtrl = TextEditingController(text: '10');
  final _lateFeeCtrl = TextEditingController(text: '0');
  final List<BankAccountEntry> _bankAccounts = [];

  final List<String> _stepTitles = [
    'Society Info',
    'Flats',
    'Staff',
    'Owners',
    'Finance & Bank',
    'Review',
  ];

  @override
  void initState() {
    super.initState();
    final soc = widget.state.currentSociety;
    _nameCtrl = TextEditingController(text: soc?.name ?? widget.state.societyName);
    _codeCtrl = TextEditingController(text: soc?.code ?? '');
    _addressCtrl = TextEditingController(text: soc?.address ?? '');
    _cityCtrl = TextEditingController(text: soc?.city ?? '');
    _pinCtrl = TextEditingController(text: soc?.pincode ?? '');

    if ((soc?.totalFlats ?? 0) > 0) {
      _totalFlatsCtrl.text = soc!.totalFlats.toString();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _pinCtrl.dispose();
    _wingNameCtrl.dispose();
    _floorsCtrl.dispose();
    _totalFlatsCtrl.dispose();
    _guardNameCtrl.dispose();
    _guardPhoneCtrl.dispose();
    _accountantNameCtrl.dispose();
    _accountantPhoneCtrl.dispose();
    _bhk1Ctrl.dispose();
    _bhk2Ctrl.dispose();
    _bhk3Ctrl.dispose();
    _perSqFtCtrl.dispose();
    _dueDayCtrl.dispose();
    _lateFeeCtrl.dispose();
    super.dispose();
  }

  String get _maintenanceSummary {
    if (_billingMode == 'sqft') {
      final rate = _perSqFtCtrl.text.trim();
      return rate.isNotEmpty ? '₹$rate / sq. ft. / mo' : 'Not set';
    }
    final parts = <String>[];
    if (_bhk1Ctrl.text.trim().isNotEmpty) parts.add('1BHK: ₹${_bhk1Ctrl.text.trim()}');
    if (_bhk2Ctrl.text.trim().isNotEmpty) parts.add('2BHK: ₹${_bhk2Ctrl.text.trim()}');
    if (_bhk3Ctrl.text.trim().isNotEmpty) parts.add('3BHK: ₹${_bhk3Ctrl.text.trim()}');
    return parts.isNotEmpty ? parts.join(' | ') : 'Not set';
  }

  void _generateFlats() {
    final floors = int.tryParse(_floorsCtrl.text.trim()) ?? 0;
    final totalFlats = int.tryParse(_totalFlatsCtrl.text.trim()) ?? 0;
    if (floors < 1 || totalFlats < 1) {
      AppSnackbar.showError(context, 'Enter valid Total Floors and Total No. of Flats.');
      return;
    }

    final prefix = _wingNameCtrl.text.trim().replaceAll(RegExp(r'Wing\s*', caseSensitive: false), '').trim();
    final flats = <({String flatNumber, int floor})>[];

    final basePerFloor = totalFlats ~/ floors;
    final extra = totalFlats % floors;

    for (int f = 1; f <= floors; f++) {
      final unitsOnFloor = basePerFloor + (f <= extra ? 1 : 0);
      for (int u = 1; u <= unitsOnFloor; u++) {
        final unitStr = u < 10 ? '0$u' : '$u';
        final label = '${prefix.isNotEmpty ? "$prefix-" : ""}$f$unitStr';
        flats.add((flatNumber: label, floor: f));
      }
    }
    setState(() {
      _generatedFlats
        ..clear()
        ..addAll(flats);
    });
  }

  Future<void> _saveAndFinish() async {
    setState(() => _isSaving = true);
    try {
      if (_generatedFlats.isNotEmpty) {
        final floors = int.tryParse(_floorsCtrl.text.trim()) ?? 1;
        final building = await widget.state.addBuilding(
          name: _wingNameCtrl.text.trim().isNotEmpty ? _wingNameCtrl.text.trim() : 'Wing A',
          totalFloors: floors,
        );
        if (building != null) {
          final flatModels = _generatedFlats.map((f) => Flat(
                societyId: widget.state.currentSocietyId,
                buildingId: building.id!,
                flatNumber: f.flatNumber,
                floor: f.floor,
                squareFeet: 950.0,
                intercomNumber: f.flatNumber,
                status: 'unassigned',
              )).toList();
          await widget.state.client.society.bulkCreateFlats(flatModels);
        }
      }

      if (_guardNameCtrl.text.trim().isNotEmpty && _guardPhoneCtrl.text.trim().length >= 10) {
        await widget.state.createNewUser(
          fullName: _guardNameCtrl.text.trim(),
          phone: _guardPhoneCtrl.text.trim(),
          flatNumber: 'GATE',
          role: UserRole.guard,
          email: '',
          makeActive: false,
        );
      }
      if (_accountantNameCtrl.text.trim().isNotEmpty && _accountantPhoneCtrl.text.trim().length >= 10) {
        await widget.state.createNewUser(
          fullName: _accountantNameCtrl.text.trim(),
          phone: _accountantPhoneCtrl.text.trim(),
          flatNumber: 'OFFICE',
          role: UserRole.accountant,
          email: '',
          makeActive: false,
        );
      }

      for (final owner in _owners) {
        await widget.state.sendInvitation(
          flatNumber: owner.flat,
          inviteeName: owner.name,
          phone: owner.phone,
          email: owner.email.isNotEmpty ? owner.email : null,
          role: owner.isCommitteeMember ? UserRole.chairman : UserRole.resident,
          occupancyType: owner.isCommitteeMember ? 'committee_member' : 'owner',
        );
      }

      final bankDesc = _bankAccounts
          .map((b) => '${b.bankName} (${b.accountNumber}, IFSC: ${b.ifscCode}, UPI: ${b.upiId})')
          .join('; ');

      final upiMatch = _bankAccounts.where((b) => b.upiId.isNotEmpty).map((b) => b.upiId).firstOrNull;
      if (upiMatch != null) {
        widget.state.setSocietyUpiId(upiMatch);
      }

      await widget.state.recordAuditEvent(
        category: AuditCategory.governance,
        action: 'SOCIETY_SETUP_COMPLETED',
        target: _nameCtrl.text.trim(),
        description: 'Flats: ${_generatedFlats.length}, Tariff: $_maintenanceSummary, Banks: $bankDesc',
      );

      await widget.state.fetchInitialData();
      if (!mounted) return;
      AppSnackbar.showSuccess(context, 'Society setup saved successfully!');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (ctx) => MemberInvitationsScreen(state: widget.state)),
      );
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Error saving setup: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _handleNext() {
    if (_currentStep < 5) {
      setState(() => _currentStep += 1);
    } else {
      _saveAndFinish();
    }
  }

  Widget _buildStepBody() {
    switch (_currentStep) {
      case 0:
        return Step1Profile(
          nameController: _nameCtrl,
          codeController: _codeCtrl,
          addressController: _addressCtrl,
          cityController: _cityCtrl,
          pincodeController: _pinCtrl,
        );
      case 1:
        return Step2WingsFlats(
          wingNameController: _wingNameCtrl,
          floorsController: _floorsCtrl,
          flatsPerFloorController: _totalFlatsCtrl,
          generatedFlats: _generatedFlats.map((e) => e.flatNumber).toList(),
          onGenerateFlats: _generateFlats,
          onClearFlats: () => setState(() => _generatedFlats.clear()),
        );
      case 2:
        return Step3Staff(
          guardNameController: _guardNameCtrl,
          guardPhoneController: _guardPhoneCtrl,
          accountantNameController: _accountantNameCtrl,
          accountantPhoneController: _accountantPhoneCtrl,
        );
      case 3:
        return Step4OwnerImport(
          owners: _owners,
          availableFlats: _generatedFlats.map((e) => e.flatNumber).toList(),
          onAddOwner: (entry) => setState(() => _owners.add(entry)),
          onAddBulkOwners: (entries) => setState(() => _owners.addAll(entries)),
          onToggleCommittee: (idx) => setState(() {
            _owners[idx] = _owners[idx].copyWith(isCommitteeMember: !_owners[idx].isCommitteeMember);
          }),
          onRemoveOwner: (idx) => setState(() => _owners.removeAt(idx)),
        );
      case 4:
        return Step5Finance(
          billingMode: _billingMode,
          onBillingModeChanged: (mode) => setState(() => _billingMode = mode),
          bhk1Controller: _bhk1Ctrl,
          bhk2Controller: _bhk2Ctrl,
          bhk3Controller: _bhk3Ctrl,
          perSqFtController: _perSqFtCtrl,
          dueDateController: _dueDayCtrl,
          lateFeeController: _lateFeeCtrl,
          bankAccounts: _bankAccounts,
          onAddBankAccount: (entry) => setState(() => _bankAccounts.add(entry)),
          onRemoveBankAccount: (idx) => setState(() => _bankAccounts.removeAt(idx)),
        );
      case 5:
        return Step6Review(
          societyName: _nameCtrl.text,
          societyCode: _codeCtrl.text,
          address: _addressCtrl.text,
          totalFlats: _generatedFlats.length,
          guardName: _guardNameCtrl.text,
          accountantName: _accountantNameCtrl.text,
          totalOwners: _owners.length,
          committeeCount: _owners.where((o) => o.isCommitteeMember).length,
          maintenanceSummary: _maintenanceSummary,
          bankCount: _bankAccounts.length,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar(
        title: 'Society Setup Wizard',
        subtitle: 'Step ${_currentStep + 1} of 6: ${_stepTitles[_currentStep]}',
      ),
      body: ResponsiveContainer(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: Row(
                children: List.generate(6, (idx) {
                  final isDone = idx < _currentStep;
                  final isCurrent = idx == _currentStep;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: isDone || isCurrent ? AppColors.primaryNavy : AppColors.border(context),
                        borderRadius: AppRadii.borderFull,
                      ),
                    ),
                  );
                }),
              ),
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                padding: AppSpacing.screenPadding,
                child: _buildStepBody(),
              ),
            ),
            Container(
              padding: AppSpacing.screenPadding,
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                border: Border(top: BorderSide(color: AppColors.border(context))),
              ),
              child: Row(
                children: [
                  if (_currentStep > 0)
                    Expanded(
                      child: AppButton.outline(
                        label: 'Previous',
                        onPressed: _isSaving ? null : () => setState(() => _currentStep -= 1),
                      ),
                    )
                  else
                    const Spacer(),
                  AppSpacing.hGapMd,
                  Expanded(
                    child: AppButton.primary(
                      label: _currentStep == 5 ? 'Save & Finish' : 'Continue',
                      icon: _currentStep == 5 ? Icons.check_circle_rounded : Icons.arrow_forward_rounded,
                      isLoading: _isSaving,
                      onPressed: _isSaving ? null : _handleNext,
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
