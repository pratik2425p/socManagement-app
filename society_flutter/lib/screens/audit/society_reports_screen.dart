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

  String _xmlEscape(String v) => v
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  String _buildTallyXml() {
    final buf = StringBuffer()
      ..writeln('<ENVELOPE>')
      ..writeln('  <HEADER><TALLYREQUEST>Import Data</TALLYREQUEST></HEADER>')
      ..writeln('  <BODY><IMPORTDATA><REQUESTDESC><REPORTNAME>Vouchers</REPORTNAME></REQUESTDESC><REQUESTDATA>');

    for (final b in state.bills.where((b) => b.status == BillStatus.paid)) {
      final total = (b.amount + b.lateFee).toStringAsFixed(2);
      final dt = b.dueDate;
      final yyyymmdd = '${dt.year}${dt.month.toString().padLeft(2, '0')}${dt.day.toString().padLeft(2, '0')}';
      buf.writeln('    <TALLYMESSAGE xmlns:UDF="TallyUDF">');
      buf.writeln('      <VOUCHER VCHTYPE="Receipt" ACTION="Create">');
      buf.writeln('        <DATE>$yyyymmdd</DATE>');
      buf.writeln('        <VOUCHERNUMBER>${_xmlEscape(b.billNumber)}</VOUCHERNUMBER>');
      buf.writeln('        <PARTYLEDGERNAME>Flat ${_xmlEscape(b.flatNumber)}</PARTYLEDGERNAME>');
      buf.writeln('        <NARRATION>Maintenance ${_xmlEscape(b.billingMonth)} - Flat ${_xmlEscape(b.flatNumber)}</NARRATION>');
      buf.writeln('        <ALLLEDGERENTRIES.LIST>');
      buf.writeln('          <LEDGERNAME>Society Bank Account</LEDGERNAME><ISDEEMEDPOSITIVE>Yes</ISDEEMEDPOSITIVE><AMOUNT>-$total</AMOUNT>');
      buf.writeln('        </ALLLEDGERENTRIES.LIST>');
      buf.writeln('        <ALLLEDGERENTRIES.LIST>');
      buf.writeln('          <LEDGERNAME>Maintenance Charges</LEDGERNAME><ISDEEMEDPOSITIVE>No</ISDEEMEDPOSITIVE><AMOUNT>$total</AMOUNT>');
      buf.writeln('        </ALLLEDGERENTRIES.LIST>');
      buf.writeln('      </VOUCHER>');
      buf.writeln('    </TALLYMESSAGE>');
    }

    for (final v in state.vouchers.where((v) => v.status == VoucherStatus.approved || v.status == VoucherStatus.postedToLedger)) {
      final amt = v.amount.toStringAsFixed(2);
      final dt = v.createdAt;
      final yyyymmdd = '${dt.year}${dt.month.toString().padLeft(2, '0')}${dt.day.toString().padLeft(2, '0')}';
      buf.writeln('    <TALLYMESSAGE xmlns:UDF="TallyUDF">');
      buf.writeln('      <VOUCHER VCHTYPE="Payment" ACTION="Create">');
      buf.writeln('        <DATE>$yyyymmdd</DATE>');
      buf.writeln('        <VOUCHERNUMBER>${_xmlEscape(v.voucherNumber)}</VOUCHERNUMBER>');
      buf.writeln('        <PARTYLEDGERNAME>${_xmlEscape(v.requestedByName)}</PARTYLEDGERNAME>');
      buf.writeln('        <NARRATION>${_xmlEscape(v.title)}</NARRATION>');
      buf.writeln('        <ALLLEDGERENTRIES.LIST>');
      buf.writeln('          <LEDGERNAME>${_xmlEscape(v.category)}</LEDGERNAME><ISDEEMEDPOSITIVE>Yes</ISDEEMEDPOSITIVE><AMOUNT>-$amt</AMOUNT>');
      buf.writeln('        </ALLLEDGERENTRIES.LIST>');
      buf.writeln('        <ALLLEDGERENTRIES.LIST>');
      buf.writeln('          <LEDGERNAME>Society Bank Account</LEDGERNAME><ISDEEMEDPOSITIVE>No</ISDEEMEDPOSITIVE><AMOUNT>$amt</AMOUNT>');
      buf.writeln('        </ALLLEDGERENTRIES.LIST>');
      buf.writeln('      </VOUCHER>');
      buf.writeln('    </TALLYMESSAGE>');
    }

    buf
      ..writeln('  </REQUESTDATA></IMPORTDATA></BODY>')
      ..writeln('</ENVELOPE>');
    return buf.toString();
  }

  double _tdsRateFor(VoucherRequest v) {
    final cat = v.category.toLowerCase();
    if (cat.contains('audit') || cat.contains('legal') || cat.contains('consult')) return 0.10;
    if (v.amount >= 30000) return 0.02;
    return 0.0;
  }

  String _buildTdsCsv() {
    final buf = StringBuffer();
    buf.writeln('Voucher,Date,Title,Category,GrossAmount,TDSRate,TDSAmount,NetPayable');
    final approved = state.vouchers.where(
      (v) => v.status == VoucherStatus.approved || v.status == VoucherStatus.postedToLedger,
    );
    for (final v in approved) {
      final rate = _tdsRateFor(v);
      final tds = v.amount * rate;
      final net = v.amount - tds;
      final dt = '${v.createdAt.day}/${v.createdAt.month}/${v.createdAt.year}';
      buf.writeln('${v.voucherNumber},$dt,"${v.title}",${v.category},${v.amount.toStringAsFixed(2)},${(rate * 100).toStringAsFixed(0)}%,${tds.toStringAsFixed(2)},${net.toStringAsFixed(2)}');
    }
    return buf.toString();
  }

  void _showGstr2bMatchDialog(BuildContext context) {
    final gstrCtrl = TextEditingController();
    final approved = state.vouchers
        .where((v) => v.status == VoucherStatus.approved || v.status == VoucherStatus.postedToLedger)
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('GSTR-2B Matching Engine'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste GSTR-2B CSV / invoice lines below to check which approved society expenses appear in GSTR-2B.',
                style: TextStyle(fontSize: 12),
              ),
              AppSpacing.vGapMd,
              TextField(
                controller: gstrCtrl,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'e.g. 27AAACA1234A1Z5, Pump Repair, 4500',
                  border: OutlineInputBorder(borderRadius: AppRadii.borderMd),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton(
            onPressed: () {
              final raw = gstrCtrl.text.toLowerCase();
              if (raw.trim().isEmpty) return;
              int matched = 0;
              for (final v in approved) {
                final amt = v.amount.toStringAsFixed(0);
                if (raw.contains(v.voucherNumber.toLowerCase()) ||
                    raw.contains(v.title.toLowerCase()) ||
                    raw.contains(amt)) {
                  matched++;
                }
              }
              Navigator.pop(ctx);
              final missing = approved.length - matched;
              AppSnackbar.showInfo(
                context,
                'GSTR-2B Check: $matched matched, $missing missing from GSTR-2B.',
              );
            },
            child: const Text('Run Match'),
          ),
        ],
      ),
    );
  }

  Widget _statementRow(String label, String amount, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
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
              const AppSectionHeader(
                title: 'CA Financial Statements',
                subtitle: 'Auto-generated from live bills & vouchers',
                padding: EdgeInsets.zero,
              ),
              AppSpacing.vGapSm,
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Income & Expenditure (I&E)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const Divider(height: 16),
                    _statementRow('Maintenance Billed (Accrual)', '₹${(totalCollected + totalDue).toStringAsFixed(0)}'),
                    _statementRow('Less: Approved Expenses', '₹${totalSpent.toStringAsFixed(0)}', color: AppColors.error),
                    const Divider(height: 12),
                    _statementRow(
                      'Net Surplus / (Deficit)',
                      '₹${(totalCollected + totalDue - totalSpent).toStringAsFixed(0)}',
                      bold: true,
                      color: (totalCollected + totalDue - totalSpent) >= 0 ? AppColors.success : AppColors.error,
                    ),
                  ],
                ),
              ),
              AppSpacing.vGapSm,
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Trial Balance & Balance Sheet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const Divider(height: 16),
                    _statementRow('Cash / Bank Balance (Dr)', '₹${(totalCollected - totalSpent).toStringAsFixed(0)}'),
                    _statementRow('Member Receivables (Dr)', '₹${totalDue.toStringAsFixed(0)}'),
                    _statementRow('Approved Expenses (Dr)', '₹${totalSpent.toStringAsFixed(0)}'),
                    _statementRow('Maintenance Income (Cr)', '₹${(totalCollected + totalDue).toStringAsFixed(0)}'),
                    const Divider(height: 12),
                    _statementRow(
                      'Total Assets = Corpus + Surplus',
                      '₹${(totalCollected - totalSpent + totalDue).toStringAsFixed(0)}',
                      bold: true,
                      color: AppColors.accentTeal,
                    ),
                  ],
                ),
              ),
              AppSpacing.vGapSm,
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TDS Register & GSTR-2B Compliance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const Divider(height: 16),
                    Builder(
                      builder: (context) {
                        final approved = state.vouchers.where(
                          (v) => v.status == VoucherStatus.approved || v.status == VoucherStatus.postedToLedger,
                        ).toList();
                        final totalTds = approved.fold<double>(0, (s, v) => s + (v.amount * _tdsRateFor(v)));
                        final tdsApplicableCount = approved.where((v) => _tdsRateFor(v) > 0).length;
                        return Column(
                          children: [
                            _statementRow('Approved Vouchers Reviewed', '${approved.length}'),
                            _statementRow('TDS Applicable (194C / 194J)', '$tdsApplicableCount'),
                            _statementRow('Total TDS Deductible', '₹${totalTds.toStringAsFixed(0)}', bold: true, color: AppColors.primaryNavy),
                          ],
                        );
                      },
                    ),
                    AppSpacing.vGapMd,
                    Row(
                      children: [
                        Expanded(
                          child: AppButton.outline(
                            label: 'Copy TDS CSV',
                            icon: Icons.table_view_rounded,
                            height: 36,
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: _buildTdsCsv()));
                              AppSnackbar.showSuccess(context, 'TDS Register CSV copied!');
                            },
                          ),
                        ),
                        AppSpacing.hGapSm,
                        Expanded(
                          child: AppButton.secondary(
                            label: 'GSTR-2B Match',
                            icon: Icons.fact_check_outlined,
                            height: 36,
                            onPressed: () => _showGstr2bMatchDialog(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
              Row(
                children: [
                  Expanded(
                    child: AppButton.primary(
                      label: 'Copy CSV',
                      icon: Icons.copy_all_rounded,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _buildCsvReport()));
                        AppSnackbar.showSuccess(context, 'CSV report copied to clipboard!');
                      },
                    ),
                  ),
                  AppSpacing.hGapSm,
                  Expanded(
                    child: AppButton.secondary(
                      label: 'Tally XML',
                      icon: Icons.code_rounded,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _buildTallyXml()));
                        AppSnackbar.showSuccess(context, 'Tally XML copied to clipboard!');
                      },
                    ),
                  ),
                ],
              ),
              AppSpacing.vGapXxl,
            ],
          ),
        ),
      ),
    );
  }
}
