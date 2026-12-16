import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:society_client/society_client.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';

/// Accountant Bulk Monthly Bill Generator & Direct UPI UTR Verifier
class AccountantBillingAndUpiSection extends StatefulWidget {
  final SocietyState state;
  const AccountantBillingAndUpiSection({super.key, required this.state});

  @override
  State<AccountantBillingAndUpiSection> createState() => _AccountantBillingAndUpiSectionState();
}

class _AccountantBillingAndUpiSectionState extends State<AccountantBillingAndUpiSection> {
  late final TextEditingController _monthCtrl;
  final _amountCtrl = TextEditingController();
  final _sinkingCtrl = TextEditingController(text: '0');
  bool _perSqFt = false;
  bool _nonOccupancy10Pct = true;
  bool _isGenerating = false;
  int? _verifyingBillId;

  @override
  void initState() {
    super.initState();
    _monthCtrl = TextEditingController(text: DateFormat('MMM yyyy').format(DateTime.now()));
  }

  @override
  void dispose() {
    _monthCtrl.dispose();
    _amountCtrl.dispose();
    _sinkingCtrl.dispose();
    super.dispose();
  }

  Future<void> _generateBulkBills() async {
    final month = _monthCtrl.text.trim();
    final rate = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final sinking = double.tryParse(_sinkingCtrl.text.trim()) ?? 0;
    if (month.isEmpty || rate <= 0) {
      AppSnackbar.showError(context, 'Enter valid billing month and ${_perSqFt ? "rate per sq.ft." : "amount"}.');
      return;
    }
    if (widget.state.flats.isEmpty) {
      AppSnackbar.showError(context, 'No flats found. Complete Society Setup first.');
      return;
    }

    setState(() => _isGenerating = true);
    int createdCount = 0;
    final now = DateTime.now();
    final due = DateTime(now.year, now.month, 10).isBefore(now)
        ? DateTime(now.year, now.month + 1, 10)
        : DateTime(now.year, now.month, 10);

    for (final flat in widget.state.flats) {
      final exists = widget.state.bills.any(
        (b) => b.flatNumber == flat.flatNumber && b.billingMonth.toLowerCase() == month.toLowerCase(),
      );
      if (exists) continue;

      final baseAmount = _perSqFt
          ? ((flat.squareFeet > 0 ? flat.squareFeet : 1000) * rate)
          : rate;
      final isRented = flat.status.toLowerCase().contains('rent') ||
          flat.status.toLowerCase().contains('tenan') ||
          widget.state.tenantNocs.any(
            (n) => n.flatNumber.toUpperCase() == flat.flatNumber.toUpperCase() &&
                n.status == NocStatus.approved,
          );
      final nonOccCharge = (_nonOccupancy10Pct && isRented) ? (baseAmount * 0.10) : 0.0;
      final totalBillAmount = (baseAmount + sinking + nonOccCharge).roundToDouble();

      final bill = MaintenanceBill(
        societyId: widget.state.currentSocietyId,
        flatId: flat.id ?? 1,
        flatNumber: flat.flatNumber,
        billNumber: 'BILL-${flat.flatNumber}-${now.month}${now.year % 100}',
        billingMonth: month,
        amount: totalBillAmount,
        lateFee: 0,
        status: BillStatus.unpaid,
        dueDate: due,
        issuedAt: now,
      );
      try {
        await widget.state.client.maintenance.createBill(bill);
        createdCount++;
      } catch (_) {}
    }

    await widget.state.fetchInitialData();
    if (!mounted) return;
    setState(() => _isGenerating = false);
    AppSnackbar.showSuccess(context, 'Generated $createdCount bills for $month!');
  }

  Future<void> _verifyUtr(Map<String, dynamic> sub) async {
    final billId = sub['billId'] as int?;
    if (billId == null) return;
    setState(() => _verifyingBillId = billId);

    try {
      final bill = widget.state.bills.where((b) => b.id == billId).firstOrNull;
      final now = DateTime.now();
      final record = PaymentRecord(
        societyId: widget.state.currentSocietyId,
        billId: billId,
        flatId: bill?.flatId ?? 1,
        flatNumber: sub['flat'] as String? ?? '',
        payerName: 'Resident (${sub['flat'] ?? ''})',
        amount: (sub['amount'] as num?)?.toDouble() ?? 0,
        paymentMethod: 'UPI Direct',
        transactionReference: sub['utr'] as String? ?? '',
        receiptNumber: 'RCPT-${now.millisecondsSinceEpoch.toString().substring(7)}',
        paymentDate: now,
        isVerified: true,
      );
      await widget.state.client.maintenance.recordPayment(record);
      await widget.state.fetchInitialData();
      if (mounted) {
        AppSnackbar.showSuccess(context, 'Verified UTR ${sub['utr']} & marked bill PAID!');
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Verification failed: $e');
    } finally {
      if (mounted) setState(() => _verifyingBillId = null);
    }
  }

  Future<void> _showBankAutoMatchDialog(List<Map<String, dynamic>> pendingUtrProofs) async {
    final stmtCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bank Statement Auto-Match'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste bank statement CSV / text lines below. Any matching pending UPI UTR numbers will be verified automatically.',
                style: TextStyle(fontSize: 12),
              ),
              AppSpacing.vGapMd,
              TextField(
                controller: stmtCtrl,
                maxLines: 6,
                decoration: InputDecoration(
                  hintText: 'e.g. 08/12/2026 UPI/434218901234 CR 2500.00',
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
              final raw = stmtCtrl.text.trim();
              if (raw.isEmpty) return;
              Navigator.pop(ctx);
              int matched = 0;
              for (final p in pendingUtrProofs) {
                final utr = (p['utr'] as String? ?? '').trim();
                if (utr.length >= 6 && raw.contains(utr)) {
                  await _verifyUtr(p);
                  matched++;
                }
              }
              if (mounted) {
                if (matched > 0) {
                  AppSnackbar.showSuccess(context, 'Auto-matched & verified $matched UTR payment(s)!');
                } else {
                  AppSnackbar.showWarning(context, 'No pending UTRs matched in statement text.');
                }
              }
            },
            child: const Text('Match & Verify'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingUtrProofs = <Map<String, dynamic>>[];
    final seenBillIds = <int>{};
    for (final log in widget.state.auditLogs) {
      if (log.action == 'UPI_PAYMENT_SUBMITTED') {
        try {
          final m = jsonDecode(log.description) as Map<String, dynamic>;
          final billId = m['billId'] as int?;
          if (billId != null && !seenBillIds.contains(billId)) {
            final isStillUnpaid = widget.state.bills.any((b) => b.id == billId && b.status != BillStatus.paid);
            if (isStillUnpaid) {
              seenBillIds.add(billId);
              pendingUtrProofs.add(m);
            }
          }
        } catch (_) {}
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader(
          title: '1-Click Monthly Billing',
          subtitle: 'Generate maintenance bills for all flats at once',
          padding: EdgeInsets.zero,
        ),
        AppSpacing.vGapSm,
        AppCard(
          child: Column(
            children: [
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Fixed / Flat'),
                    selected: !_perSqFt,
                    onSelected: (_) => setState(() => _perSqFt = false),
                  ),
                  AppSpacing.hGapSm,
                  ChoiceChip(
                    label: const Text('Per Sq.Ft.'),
                    selected: _perSqFt,
                    onSelected: (_) => setState(() => _perSqFt = true),
                  ),
                ],
              ),
              AppSpacing.vGapMd,
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _monthCtrl,
                      label: 'Billing Month *',
                      hint: 'e.g. Dec 2026',
                    ),
                  ),
                  AppSpacing.hGapMd,
                  Expanded(
                    child: AppTextField(
                      controller: _amountCtrl,
                      label: _perSqFt ? 'Rate / Sq.Ft. (₹) *' : 'Amount per Flat (₹) *',
                      hint: _perSqFt ? 'e.g. 2.5' : 'e.g. 2500',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ],
              ),
              AppSpacing.vGapSm,
              AppTextField(
                controller: _sinkingCtrl,
                label: 'Sinking Fund Add-on (₹ Optional)',
                hint: 'e.g. 250',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _nonOccupancy10Pct,
                onChanged: (v) => setState(() => _nonOccupancy10Pct = v),
                title: const Text('Non-Occupancy Charge (+10%)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: const Text('Auto-apply 10% surcharge on rented/tenant flats', style: TextStyle(fontSize: 11)),
              ),
              AppSpacing.vGapMd,
              AppButton.primary(
                label: 'Generate Bills (${widget.state.flats.length} Flats)',
                icon: Icons.receipt_long_rounded,
                isLoading: _isGenerating,
                isFullWidth: true,
                onPressed: _isGenerating ? null : _generateBulkBills,
              ),
            ],
          ),
        ),

        if (pendingUtrProofs.isNotEmpty) ...[
          AppSpacing.vGapXl,
          AppSectionHeader(
            title: 'Pending UPI Verifications (${pendingUtrProofs.length})',
            subtitle: 'Confirm UTRs submitted by residents',
            actionLabel: 'Bank Auto-Match',
            onAction: () => _showBankAutoMatchDialog(pendingUtrProofs),
            padding: EdgeInsets.zero,
          ),
          AppSpacing.vGapSm,
          ...pendingUtrProofs.map((p) {
            final billId = p['billId'] as int?;
            final isBusy = _verifyingBillId == billId;
            return AppCard(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: ListTile(
                title: Text('Flat ${p['flat']} • ₹${p['amount']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: Text('Bill: ${p['billNumber']} • UTR: ${p['utr']}'),
                trailing: AppButton.primary(
                  label: 'Verify & Pay',
                  isLoading: isBusy,
                  onPressed: isBusy ? null : () => _verifyUtr(p),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
