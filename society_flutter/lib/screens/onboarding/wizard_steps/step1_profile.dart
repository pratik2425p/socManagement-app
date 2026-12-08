import 'package:flutter/material.dart';
import '../../../../core/core.dart';

/// Wizard Step 1: Read-Only Society Profile (Pre-filled by Super Admin)
class Step1Profile extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController codeController;
  final TextEditingController addressController;
  final TextEditingController cityController;
  final TextEditingController pincodeController;

  const Step1Profile({
    super.key,
    required this.nameController,
    required this.codeController,
    required this.addressController,
    required this.cityController,
    required this.pincodeController,
  });

  Widget _infoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context))),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value.isNotEmpty ? value : '—',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
          title: 'Society Details',
          subtitle: 'Pre-filled from Super Admin Portal',
          padding: EdgeInsets.zero,
        ),
        AppSpacing.vGapMd,
        AppCard(
          child: Column(
            children: [
              _infoRow(context, 'Society Name', nameController.text),
              const Divider(height: 16),
              _infoRow(context, 'Registration Code', codeController.text),
              const Divider(height: 16),
              _infoRow(context, 'Address', addressController.text),
              const Divider(height: 16),
              _infoRow(context, 'City', cityController.text),
              const Divider(height: 16),
              _infoRow(context, 'PIN Code', pincodeController.text),
            ],
          ),
        ),
        AppSpacing.vGapMd,
        Container(
          padding: AppSpacing.insetAllMd,
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            borderRadius: AppRadii.borderMd,
          ),
          child: const Row(
            children: [
              Icon(Icons.verified_outlined, size: 18, color: AppColors.primaryNavy),
              AppSpacing.hGapSm,
              Expanded(
                child: Text(
                  'Society profile is managed by the Super Admin. Tap Continue to configure floors & flats.',
                  style: TextStyle(fontSize: 12, color: AppColors.primaryNavy),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
