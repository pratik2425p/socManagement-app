import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../core/core.dart';
import '../../services/society_state.dart';

/// Compliance Audit Trail Screen
class AuditTrailScreen extends StatefulWidget {
  final SocietyState state;
  const AuditTrailScreen({super.key, required this.state});

  @override
  State<AuditTrailScreen> createState() => _AuditTrailScreenState();
}

class _AuditTrailScreenState extends State<AuditTrailScreen> {
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'Financial',
    'Gate & Security',
    'Governance',
    'Member & Flat',
    'Amenity',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.state.auditLogs.isEmpty) {
      widget.state.loadAuditLogs();
    }
  }

  String _categoryLabel(AuditCategory category) {
    switch (category) {
      case AuditCategory.financial:
        return 'Financial';
      case AuditCategory.gateSecurity:
        return 'Gate & Security';
      case AuditCategory.governance:
        return 'Governance';
      case AuditCategory.memberFlat:
        return 'Member & Flat';
      case AuditCategory.amenity:
        return 'Amenity';
    }
  }

  @override
  Widget build(BuildContext context) {
    final allLogs = widget.state.auditLogs;

    final filteredLogs = _selectedCategory == 'All'
        ? allLogs
        : allLogs.where((l) => _categoryLabel(l.category) == _selectedCategory).toList();

    return Scaffold(
      appBar: const AppAppBar(title: 'Activity log'),
      body: ResponsiveContainer(
        child: Column(
          children: [

            // Category Chips Bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      selectedColor: AppColors.primaryContainer,
                      labelStyle: TextStyle(
                        color: isSelected ? AppColors.primaryNavy : AppColors.textSecondary(context),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedCategory = cat);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 1),

            // Log Entries List
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await widget.state.loadAuditLogs();
                },
                child: filteredLogs.isEmpty
                    ? (widget.state.isLoading
                        ? ListView.builder(
                            padding: AppSpacing.screenPadding,
                            itemCount: 4,
                            itemBuilder: (ctx, i) => const Padding(
                              padding: EdgeInsets.only(bottom: AppSpacing.sm),
                              child: AppSkeleton(width: double.infinity, height: 85, borderRadius: AppRadii.borderMd),
                            ),
                          )
                        : ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 60),
                              AppEmptyState(
                                icon: Icons.shield_outlined,
                                title: 'No Audit Records',
                                message: 'Events logged in this category will appear here.',
                              ),
                            ],
                          ))
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: AppSpacing.screenPadding,
                        itemCount: filteredLogs.length,
                        itemBuilder: (ctx, i) => _buildAuditCard(context, filteredLogs[i]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuditCard(BuildContext context, AuditLog item) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final categoryText = _categoryLabel(item.category);

    Color categoryColor;
    IconData categoryIcon;
    switch (item.category) {
      case AuditCategory.financial:
        categoryColor = AppColors.success;
        categoryIcon = Icons.account_balance_wallet_rounded;
        break;
      case AuditCategory.gateSecurity:
        categoryColor = AppColors.warning;
        categoryIcon = Icons.shield_rounded;
        break;
      case AuditCategory.governance:
        categoryColor = const Color(0xFF7C3AED);
        categoryIcon = Icons.how_to_vote_rounded;
        break;
      case AuditCategory.memberFlat:
        categoryColor = AppColors.accentTeal;
        categoryIcon = Icons.apartment_rounded;
        break;
      case AuditCategory.amenity:
        categoryColor = AppColors.primaryNavy;
        categoryIcon = Icons.event_note_rounded;
        break;
    }

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: categoryColor.withValues(alpha: 0.15),
                        borderRadius: AppRadii.borderSm,
                      ),
                      child: Icon(categoryIcon, size: 16, color: categoryColor),
                    ),
                    AppSpacing.hGapSm,
                    Flexible(
                      child: Text(
                        item.action,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.hGapSm,
              AppStatusChip(label: categoryText),
            ],
          ),
          AppSpacing.vGapSm,
          Text(
            item.description,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
              height: 1.35,
            ),
          ),
          AppSpacing.vGapSm,
          Row(
            children: [
              Expanded(
                child: Text(
                  'By: ${item.actorName} (${item.actorRole.name.toUpperCase()})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
                ),
              ),
              AppSpacing.hGapSm,
              Text(
                '${item.timestamp.hour.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')} • ${item.timestamp.day}/${item.timestamp.month}',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
