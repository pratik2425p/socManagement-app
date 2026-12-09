import 'package:flutter/material.dart';
import '../../../../core/core.dart';

/// Wizard Step 6: Review & Final Confirmation
class Step6Review extends StatelessWidget {
  final String societyName;
  final String societyCode;
  final String address;
  final int totalFlats;
  final String guardName;
  final String accountantName;
  final int totalOwners;
  final int committeeCount;
  final String maintenanceSummary;
  final int bankCount;

  const Step6Review({
    super.key,
    required this.societyName,
    required this.societyCode,
    required this.address,
    required this.totalFlats,
    required this.guardName,
    required this.accountantName,
    required this.totalOwners,
    required this.committeeCount,
    required this.maintenanceSummary,
    required this.bankCount,
  });

  Widget _buildRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value.isNotEmpty ? value : '—',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader(
          title: 'Review Society Configuration',
          subtitle: 'Verify details before saving',
          padding: EdgeInsets.zero,
        ),
        AppSpacing.vGapMd,
        AppCard(
          child: Column(
            children: [
              _buildRow(context, 'Society Name', societyName),
              _buildRow(context, 'Registration Code', societyCode),
              _buildRow(context, 'Address', address),
              const Divider(height: 18),
              _buildRow(context, 'Total Flats Configured', '$totalFlats Units'),
              _buildRow(context, 'Security Guard', guardName.isNotEmpty ? guardName : 'Not added'),
              _buildRow(context, 'Accountant', accountantName.isNotEmpty ? accountantName : 'Not added'),
              _buildRow(context, 'Owners Added', '$totalOwners ($committeeCount Committee)'),
              const Divider(height: 18),
              _buildRow(context, 'Maintenance Tariff', maintenanceSummary),
              _buildRow(context, 'Bank / UPI Accounts', '$bankCount Added'),
            ],
          ),
        ),
        AppSpacing.vGapLg,
        Container(
          padding: AppSpacing.insetAllMd,
          decoration: BoxDecoration(
            color: AppColors.successContainer,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.successBorder),
          ),
          child: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.success, size: 22),
              AppSpacing.hGapMd,
              Expanded(
                child: Text(
                  'Saving will create the wings & flats, staff accounts, owner invitations, and maintenance bank details.',
                  style: TextStyle(fontSize: 12, color: AppColors.successDark),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
