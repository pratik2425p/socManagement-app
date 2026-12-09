import 'package:flutter/material.dart';
import '../../../../core/core.dart';

class BankAccountEntry {
  final String bankName;
  final String accountNumber;
  final String ifscCode;
  final String upiId;

  BankAccountEntry({
    required this.bankName,
    required this.accountNumber,
    required this.ifscCode,
    required this.upiId,
  });
}

/// Wizard Step 5: Flexible Maintenance Tariff (BHK / Per Sq.Ft) & Bank/UPI Details
class Step5Finance extends StatefulWidget {
  final String billingMode; // 'bhk' or 'sqft'
  final ValueChanged<String> onBillingModeChanged;
  final TextEditingController bhk1Controller;
  final TextEditingController bhk2Controller;
  final TextEditingController bhk3Controller;
  final TextEditingController perSqFtController;
  final TextEditingController dueDateController;
  final TextEditingController lateFeeController;
  final List<BankAccountEntry> bankAccounts;
  final ValueChanged<BankAccountEntry> onAddBankAccount;
  final ValueChanged<int> onRemoveBankAccount;

  const Step5Finance({
    super.key,
    required this.billingMode,
    required this.onBillingModeChanged,
    required this.bhk1Controller,
    required this.bhk2Controller,
    required this.bhk3Controller,
    required this.perSqFtController,
    required this.dueDateController,
    required this.lateFeeController,
    required this.bankAccounts,
    required this.onAddBankAccount,
    required this.onRemoveBankAccount,
  });

  @override
  State<Step5Finance> createState() => _Step5FinanceState();
}

class _Step5FinanceState extends State<Step5Finance> {
  final _bankNameCtrl = TextEditingController();
  final _accountNoCtrl = TextEditingController();
  final _ifscCtrl = TextEditingController();
  final _upiIdCtrl = TextEditingController();

  @override
  void dispose() {
    _bankNameCtrl.dispose();
    _accountNoCtrl.dispose();
    _ifscCtrl.dispose();
    _upiIdCtrl.dispose();
    super.dispose();
  }

  void _addBank() {
    final bank = _bankNameCtrl.text.trim();
    final acc = _accountNoCtrl.text.trim();
    final ifsc = _ifscCtrl.text.trim().toUpperCase();
    final upi = _upiIdCtrl.text.trim();

    if ((bank.isEmpty || acc.isEmpty) && upi.isEmpty) {
      AppSnackbar.showError(context, 'Enter Bank & Account Number or a UPI ID.');
      return;
    }

    widget.onAddBankAccount(BankAccountEntry(
      bankName: bank,
      accountNumber: acc,
      ifscCode: ifsc,
      upiId: upi,
    ));

    _bankNameCtrl.clear();
    _accountNoCtrl.clear();
    _ifscCtrl.clear();
    _upiIdCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final isSqFt = widget.billingMode == 'sqft';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader(
          title: 'Monthly Maintenance Tariff',
          subtitle: 'Choose flat-type (1/2/3 BHK) or per sq. ft. rate',
          padding: EdgeInsets.zero,
        ),
        AppSpacing.vGapMd,

        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'bhk', label: Text('1 / 2 / 3 BHK'), icon: Icon(Icons.apartment_rounded, size: 18)),
            ButtonSegment(value: 'sqft', label: Text('Per Sq. Ft.'), icon: Icon(Icons.square_foot_rounded, size: 18)),
          ],
          selected: {widget.billingMode},
          onSelectionChanged: (s) => widget.onBillingModeChanged(s.first),
        ),
        AppSpacing.vGapMd,

        if (!isSqFt)
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: widget.bhk1Controller,
                  label: '1 BHK (₹)',
                  hint: '1500',
                  keyboardType: TextInputType.number,
                ),
              ),
              AppSpacing.hGapSm,
              Expanded(
                child: AppTextField(
                  controller: widget.bhk2Controller,
                  label: '2 BHK (₹)',
                  hint: '2500',
                  keyboardType: TextInputType.number,
                ),
              ),
              AppSpacing.hGapSm,
              Expanded(
                child: AppTextField(
                  controller: widget.bhk3Controller,
                  label: '3 BHK (₹)',
                  hint: '3500',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          )
        else
          AppTextField(
            controller: widget.perSqFtController,
            label: 'Maintenance Rate per Sq. Ft. (₹) *',
            hint: 'e.g. 3.5',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            prefixIcon: const Icon(Icons.square_foot_rounded, size: 20),
          ),

        AppSpacing.vGapMd,
        Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: widget.dueDateController,
                label: 'Due Day (1-28) *',
                hint: '10',
                keyboardType: TextInputType.number,
                prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
              ),
            ),
            AppSpacing.hGapMd,
            Expanded(
              child: AppTextField(
                controller: widget.lateFeeController,
                label: 'Late Penalty (₹)',
                hint: '0',
                keyboardType: TextInputType.number,
                prefixIcon: const Icon(Icons.warning_amber_rounded, size: 18),
              ),
            ),
          ],
        ),

        AppSpacing.vGapXl,
        const AppSectionHeader(
          title: 'Add Bank & UPI Details',
          subtitle: 'Society accounts for maintenance collection',
          padding: EdgeInsets.zero,
        ),
        AppSpacing.vGapMd,
        AppCard(
          child: Column(
            children: [
              AppTextField(
                controller: _bankNameCtrl,
                label: 'Bank Name',
                hint: 'e.g. HDFC Bank / SBI',
                prefixIcon: const Icon(Icons.account_balance_outlined, size: 20),
              ),
              AppSpacing.vGapMd,
              AppTextField(
                controller: _accountNoCtrl,
                label: 'Account Number',
                hint: 'Enter bank account number',
                keyboardType: TextInputType.number,
                prefixIcon: const Icon(Icons.numbers_rounded, size: 20),
              ),
              AppSpacing.vGapMd,
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _ifscCtrl,
                      label: 'IFSC Code',
                      hint: 'HDFC0001234',
                    ),
                  ),
                  AppSpacing.hGapMd,
                  Expanded(
                    child: AppTextField(
                      controller: _upiIdCtrl,
                      label: 'Society UPI ID',
                      hint: 'society@upi',
                    ),
                  ),
                ],
              ),
              AppSpacing.vGapMd,
              AppButton.secondary(
                label: 'Add Bank / UPI Account',
                icon: Icons.add_card_rounded,
                isFullWidth: true,
                onPressed: _addBank,
              ),
            ],
          ),
        ),

        if (widget.bankAccounts.isNotEmpty) ...[
          AppSpacing.vGapMd,
          ...widget.bankAccounts.asMap().entries.map((entry) {
            final idx = entry.key;
            final b = entry.value;
            return AppCard(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined, size: 20, color: AppColors.primaryNavy),
                  AppSpacing.hGapMd,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.bankName.isNotEmpty ? '${b.bankName} • ${b.accountNumber}' : 'UPI Only',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        if (b.ifscCode.isNotEmpty || b.upiId.isNotEmpty)
                          Text(
                            [if (b.ifscCode.isNotEmpty) 'IFSC: ${b.ifscCode}', if (b.upiId.isNotEmpty) 'UPI: ${b.upiId}'].join(' • '),
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context)),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                    onPressed: () => widget.onRemoveBankAccount(idx),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}
