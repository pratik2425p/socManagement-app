import 'package:flutter/material.dart';
import '../../core/core.dart';
import '../../services/society_state.dart';
import 'widgets/saas_society_card.dart';
import 'widgets/saas_subscription_card.dart';
import 'modals/onboard_society_sheet.dart';

class SuperAdminPortalScreen extends StatefulWidget {
  final SocietyState state;
  const SuperAdminPortalScreen({super.key, required this.state});

  @override
  State<SuperAdminPortalScreen> createState() => _SuperAdminPortalScreenState();
}

class _SuperAdminPortalScreenState extends State<SuperAdminPortalScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    widget.state.loadSocieties();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Societies'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => state.loadSocieties(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.accentTeal,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(text: 'All societies'),
            Tab(text: 'Billing'),
          ],
        ),
      ),
      body: ResponsiveContainer(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildSocietiesTab(state),
            _buildBillingTab(state),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => OnboardSocietySheet.show(context, state),
        backgroundColor: AppColors.primaryNavy,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text(
          'Add society',
          style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildSocietiesTab(SocietyState state) {
    return RefreshIndicator(
      onRefresh: () => state.loadSocieties(),
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          if (state.societies.isEmpty)
            const AppEmptyState(
              icon: Icons.apartment_outlined,
              title: 'No societies yet',
              message: 'Tap "Add society" to set up the first one.',
            )
          else
            ...state.societies.map(
              (society) => SaasSocietyCard(
                society: society,
                isCurrent: state.currentSocietyId == society.id,
                state: state,
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildBillingTab(SocietyState state) {
    final metrics = state.saasMetrics;

    return RefreshIndicator(
      onRefresh: () => state.loadSocieties(),
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Monthly revenue', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
                      AppSpacing.vGapXs,
                      Text(
                        AppCurrencyFormatter.format(metrics.monthlyRecurringRevenue),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${metrics.activeSubscriptions} active',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context)),
                ),
              ],
            ),
          ),
          AppSpacing.vGapLg,
          if (state.subscriptions.isEmpty)
            const AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No active plans',
              message: 'Plans appear here once a society is added.',
            )
          else
            ...state.subscriptions.map(
              (sub) => SaasSubscriptionCard(subscription: sub),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
