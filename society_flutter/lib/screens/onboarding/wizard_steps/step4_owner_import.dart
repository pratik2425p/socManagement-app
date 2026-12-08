import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../../../core/core.dart';

class ManualOwnerEntry {
  final String name;
  final String phone;
  final String email;
  final String flat;
  final bool isCommitteeMember;

  ManualOwnerEntry({
    required this.name,
    required this.phone,
    required this.email,
    required this.flat,
    this.isCommitteeMember = false,
  });

  ManualOwnerEntry copyWith({bool? isCommitteeMember}) {
    return ManualOwnerEntry(
      name: name,
      phone: phone,
      email: email,
      flat: flat,
      isCommitteeMember: isCommitteeMember ?? this.isCommitteeMember,
    );
  }
}

/// Wizard Step 4: Manual + Simple Bulk Owner Entry & Committee Tagging
class Step4OwnerImport extends StatefulWidget {
  final List<ManualOwnerEntry> owners;
  final List<String> availableFlats;
  final ValueChanged<ManualOwnerEntry> onAddOwner;
  final ValueChanged<List<ManualOwnerEntry>> onAddBulkOwners;
  final ValueChanged<int> onToggleCommittee;
  final ValueChanged<int> onRemoveOwner;

  const Step4OwnerImport({
    super.key,
    required this.owners,
    required this.availableFlats,
    required this.onAddOwner,
    required this.onAddBulkOwners,
    required this.onToggleCommittee,
    required this.onRemoveOwner,
  });

  @override
  State<Step4OwnerImport> createState() => _Step4OwnerImportState();
}

class _Step4OwnerImportState extends State<Step4OwnerImport> {
  bool _bulkMode = false;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _flatCtrl = TextEditingController();
  final _bulkCtrl = TextEditingController();
  bool _isCommittee = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _flatCtrl.dispose();
    _bulkCtrl.dispose();
    super.dispose();
  }

  void _submitOwner() {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final flat = _flatCtrl.text.trim().toUpperCase();
    if (name.isEmpty || phone.length < 10 || flat.isEmpty) {
      AppSnackbar.showError(context, 'Enter valid owner name, 10-digit mobile, and flat.');
      return;
    }

    widget.onAddOwner(ManualOwnerEntry(
      name: name,
      phone: phone,
      email: _emailCtrl.text.trim(),
      flat: flat,
      isCommitteeMember: _isCommittee,
    ));

    _nameCtrl.clear();
    _phoneCtrl.clear();
    _emailCtrl.clear();
    _flatCtrl.clear();
    setState(() => _isCommittee = false);
  }

  void _importLines(String rawText) {
    final lines = rawText.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    final parsed = <ManualOwnerEntry>[];

    for (final line in lines) {
      final parts = line.split(RegExp(r'[,\t]')).map((e) => e.trim()).toList();
      if (parts.length < 3) continue;
      final name = parts[0];
      final phone = parts[1].replaceAll(RegExp(r'\D'), '');
      final flat = parts[2].toUpperCase();
      if (name.isEmpty || phone.length < 10 || flat.isEmpty) continue;

      final flag = parts.length > 3 ? parts[3].toLowerCase() : '';
      final isComm = flag == 'yes' || flag == 'true' || flag == 'committee' || flag == '1';
      final email = parts.length > 4 ? parts[4] : '';

      parsed.add(ManualOwnerEntry(
        name: name,
        phone: phone.length > 10 ? phone.substring(phone.length - 10) : phone,
        email: email,
        flat: flat,
        isCommitteeMember: isComm,
      ));
    }

    if (parsed.isEmpty) {
      AppSnackbar.showError(context, 'No valid rows found. Format: Name, Mobile, Flat No');
      return;
    }

    widget.onAddBulkOwners(parsed);
    _bulkCtrl.clear();
    AppSnackbar.showSuccess(context, 'Imported ${parsed.length} owners.');
  }

  Future<void> _pickCsvFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      if (bytes == null) return;
      final text = utf8.decode(bytes);
      _importLines(text);
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, 'Could not read CSV file.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader(
          title: 'Flat Owners & Committee',
          subtitle: 'Add individually or import multiple owners at once',
          padding: EdgeInsets.zero,
        ),
        AppSpacing.vGapMd,

        // Mode Switcher: Manual vs Bulk Import
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Add Manually'), icon: Icon(Icons.person_add_outlined, size: 18)),
            ButtonSegment(value: true, label: Text('Bulk Import'), icon: Icon(Icons.upload_file_outlined, size: 18)),
          ],
          selected: {_bulkMode},
          onSelectionChanged: (s) => setState(() => _bulkMode = s.first),
        ),
        AppSpacing.vGapMd,

        if (!_bulkMode)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField(
                  controller: _nameCtrl,
                  label: 'Owner Full Name *',
                  hint: 'Enter full name',
                  prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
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
                        controller: _flatCtrl,
                        label: 'Flat No. *',
                        hint: widget.availableFlats.isNotEmpty ? widget.availableFlats.first : 'A-101',
                      ),
                    ),
                  ],
                ),
                AppSpacing.vGapMd,
                AppTextField(
                  controller: _emailCtrl,
                  label: 'Email (Optional)',
                  hint: 'owner@email.com',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: const Icon(Icons.email_outlined, size: 18),
                ),
                AppSpacing.vGapSm,
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Committee Member', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Grant society committee privileges to this owner', style: TextStyle(fontSize: 12)),
                  value: _isCommittee,
                  onChanged: (v) => setState(() => _isCommittee = v),
                ),
                AppSpacing.vGapSm,
                AppButton.secondary(
                  label: 'Add Owner',
                  icon: Icons.person_add_alt_1_rounded,
                  isFullWidth: true,
                  onPressed: _submitOwner,
                ),
              ],
            ),
          )
        else
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppButton.outline(
                  label: 'Upload CSV File (.csv)',
                  icon: Icons.file_upload_outlined,
                  isFullWidth: true,
                  onPressed: _pickCsvFile,
                ),
                AppSpacing.vGapMd,
                const Text(
                  'Or paste one owner per line: Name, Mobile, Flat No, Committee (yes/no)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                ),
                AppSpacing.vGapSm,
                AppTextField(
                  controller: _bulkCtrl,
                  label: 'Paste Multiple Owners',
                  hint: 'Amit Patil, 9822112233, A-101, yes\nSneha Joshi, 9822445566, A-102, no',
                  maxLines: 5,
                ),
                AppSpacing.vGapMd,
                AppButton.secondary(
                  label: 'Import All',
                  icon: Icons.playlist_add_check_rounded,
                  isFullWidth: true,
                  onPressed: () => _importLines(_bulkCtrl.text),
                ),
              ],
            ),
          ),

        AppSpacing.vGapLg,
        if (widget.owners.isNotEmpty) ...[
          AppSectionHeader(
            title: 'Added Owners (${widget.owners.length})',
            subtitle: '${widget.owners.where((o) => o.isCommitteeMember).length} Committee Members (tap badge to toggle)',
          ),
          AppSpacing.vGapSm,
          ...widget.owners.asMap().entries.map((entry) {
            final idx = entry.key;
            final owner = entry.value;
            return AppCard(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(owner.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 2),
                        Text(
                          'Flat ${owner.flat} • ${owner.phone}',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context)),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => widget.onToggleCommittee(idx),
                    borderRadius: AppRadii.borderFull,
                    child: AppStatusChip(
                      label: owner.isCommitteeMember ? 'COMMITTEE' : 'OWNER',
                      variant: owner.isCommitteeMember ? AppStatusVariant.info : AppStatusVariant.neutral,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                    onPressed: () => widget.onRemoveOwner(idx),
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
