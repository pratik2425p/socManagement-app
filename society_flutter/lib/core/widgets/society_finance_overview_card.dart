import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../../../core/core.dart';
import '../../../../services/society_state.dart';

/// Live Society Balance, Expense Breakdown & Flashing Defaulters Banner
class SocietyFinanceOverviewCard extends StatelessWidget {
  final SocietyState state;
  const SocietyFinanceOverviewCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalCollected = state.bills
        .where((b) => b.status == BillStatus.paid)
        .fold<double>(0, (sum, b) => sum + b.amount + b.lateFee);

    final approvedExpenses = state.vouchers
        .where((v) => v.status == VoucherStatus.approved || v.status == VoucherStatus.postedToLedger)
        .toList();

    final totalSpent = approvedExpenses.fold<double>(0, (sum, v) => sum + v.amount);
    final liveBalance = totalCollected - totalSpent;

    final defaulters = state.bills
        .where((b) => b.status != BillStatus.paid)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Live Society Balance & Expenses Card
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Live Society Treasury',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  AppStatusChip(
                    label: liveBalance >= 0 ? 'SURPLUS' : 'DEFICIT',
                    variant: liveBalance >= 0 ? AppStatusVariant.success : AppStatusVariant.error,
                  ),
                ],
              ),
              AppSpacing.vGapMd,
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Available Balance', style: TextStyle(fontSize: 11, color: AppColors.textSecondary(context))),
                        Text(
                          '₹${liveBalance.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFF60A5FA) : AppColors.primaryNavy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Collected', style: TextStyle(fontSize: 11, color: AppColors.textSecondary(context))),
                        Text(
                          '₹${totalCollected.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.success),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Expenses', style: TextStyle(fontSize: 11, color: AppColors.textSecondary(context))),
                        Text(
                          '₹${totalSpent.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.error),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (approvedExpenses.isNotEmpty) ...[
                const Divider(height: 20),
                Text('Recent Expenses', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary(context))),
                AppSpacing.vGapXs,
                ...approvedExpenses.take(3).map((v) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              v.title,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '- ₹${v.amount.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.error),
                          ),
                        ],
                      ),
                    )),
              ],
            ],
          ),
        ),

        // 2. Flashing Defaulters Alert Banner
        if (defaulters.isNotEmpty) ...[
          AppSpacing.vGapMd,
          AppCard(
            color: AppColors.errorContainer,
            borderColor: AppColors.errorBorder,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: PulseDot.sos(size: 10),
                ),
                AppSpacing.hGapSm,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Maintenance Defaulters (${defaulters.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.errorDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: defaulters.take(8).map((b) {
                          final due = (b.amount + b.lateFee).toStringAsFixed(0);
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: AppRadii.borderSm,
                              border: Border.all(color: AppColors.errorBorder),
                            ),
                            child: Text(
                              '${b.flatNumber} (₹$due)',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.errorDark,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
