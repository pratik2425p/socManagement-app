import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:society_client/society_client.dart';
import '../../core/core.dart';
import '../../services/society_state.dart';

/// Financial, Collection & Defaulters Report Screen for Chairman & Accountant
class SocietyReportsScreen extends StatelessWidget {
  final SocietyState state;
  const SocietyReportsScreen({super.key, required this.state});

  String _buildCsvReport() {
    final buf = StringBuffer();
    buf.writeln('Flat,Bill Number,Month,Amount,Late Fee,Total,Status');
    for (final b in state.bills) {
      final total = b.amount + b.lateFee;
      buf.writeln('${b.flatNumber},${b.billNumber},${b.billingMonth},${b.amount},${b.lateFee},$total,${b.status.name}');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final paidBills = state.bills.where((b) => b.status == BillStatus.paid).toList();
    final unpaidBills = state.bills.where((b) => b.status != BillStatus.paid).toList();
    final totalCollected = paidBills.fold<double>(0, (s, b) => s + b.amount + b.lateFee);
    final totalDue = unpaidBills.fold<double>(0, (s, b) => s + b.amount + b.lateFee);
    final totalSpent = state.vouchers
        .where((v) => v.status == VoucherStatus.approved || v.status == VoucherStatus.postedToLedger)
        .fold<double>(0, (s, v) => s + v.amount);

    return Scaffold(
      appBar: AppAppBar(
        title: 'Society Reports',
        subtitle: state.societyName,
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: 'Copy CSV Report',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _buildCsvReport()));
              AppSnackbar.showSuccess(context, 'CSV report copied to clipboard!');
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppMetricTile(
                      title: 'Total Collected',
                      value: '₹${totalCollected.toStringAsFixed(0)}',
                      icon: Icons.payments_outlined,
                      accentColor: AppColors.success,
                    ),
                  ),
                  AppSpacing.hGapSm,
                  Expanded(
                    child: AppMetricTile(
                      title: 'Pending Dues',
                      value: '₹${totalDue.toStringAsFixed(0)}',
                      icon: Icons.warning_amber_rounded,
                      accentColor: AppColors.error,
                    ),
                  ),
                ],
              ),
              AppSpacing.vGapSm,
              AppMetricTile(
                title: 'Approved Expenses (Net Balance: ₹${(totalCollected - totalSpent).toStringAsFixed(0)})',
                value: '₹${totalSpent.toStringAsFixed(0)}',
                icon: Icons.receipt_long_outlined,
                accentColor: AppColors.primaryNavy,
              ),
              AppSpacing.vGapXl,
              AppSectionHeader(
                title: 'Defaulters Report (${unpaidBills.length})',
                padding: EdgeInsets.zero,
              ),
              AppSpacing.vGapSm,
              if (unpaidBills.isEmpty)
                const AppEmptyState(
                  icon: Icons.verified_outlined,
                  title: 'Zero Defaulters',
                  message: 'All maintenance bills are settled.',
                )
              else
                ...unpaidBills.map((b) => AppCard(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: ListTile(
                        title: Text('Flat ${b.flatNumber} • ${b.billingMonth}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text('Bill: ${b.billNumber}'),
                        trailing: Text(
                          '₹${(b.amount + b.lateFee).toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.error, fontSize: 14),
                        ),
                      ),
                    )),
              AppSpacing.vGapXl,
              AppButton.primary(
                label: 'Copy Full CSV Report',
                icon: Icons.copy_all_rounded,
                isFullWidth: true,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _buildCsvReport()));
                  AppSnackbar.showSuccess(context, 'CSV report copied to clipboard!');
                },
              ),
              AppSpacing.vGapXxl,
            ],
          ),
        ),
      ),
    );
  }
}
