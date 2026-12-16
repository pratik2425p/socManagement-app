import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../core/core.dart';
import '../services/society_state.dart';
import 'amenities/amenity_booking_screen.dart';
import 'audit/society_reports_screen.dart';
import 'dashboard/accountant_dashboard.dart';
import 'dashboard/chairman_dashboard.dart';
import 'dashboard/guard_dashboard.dart';
import 'dashboard/resident_dashboard.dart';
import 'dashboard/saas_admin_dashboard.dart';
import 'documents/document_vault_screen.dart';
import 'home/home_nav_config.dart';
import 'onboarding/member_invitations_screen.dart';
import 'polling/polling_screen.dart';
import 'profile/user_management_sheet.dart';
import 'saas/super_admin_portal_screen.dart';
import 'sign_in_screen.dart';

/// Central Shell Scaffold with Adaptive Navigation (NavigationRail on Web/Desktop, BottomNav on Mobile)
class HomeScreen extends StatefulWidget {
  final SocietyState state;
  const HomeScreen({super.key, required this.state});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  UserRole? _lastRole;

  @override
  void initState() {
    super.initState();
    _lastRole = widget.state.currentRole;
    widget.state.addListener(_onStateChange);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChange);
    super.dispose();
  }

  void _onStateChange() {
    if (!mounted) return;
    if (_lastRole != widget.state.currentRole) {
      setState(() {
        _lastRole = widget.state.currentRole;
        _currentIndex = 0; // Reset tab on role switch
      });
    } else {
      setState(() {});
    }
  }

  Widget _buildBodyForRole(UserRole role, int index) {
    final state = widget.state;
    if (state.isCaAuditor) {
      return switch (index) {
        1 => AccountantLedgerScreen(state: state),
        _ => SocietyReportsScreen(state: state),
      };
    }
    switch (role) {
      case UserRole.resident:
        return switch (index) {
          1 => AmenityBookingScreen(state: state),
          2 => PollingScreen(state: state),
          3 => DocumentVaultScreen(state: state),
          _ => ResidentDashboard(state: state),
        };

      case UserRole.chairman:
        return switch (index) {
          1 => MemberInvitationsScreen(
              state: state,
              initialFilter: 'Committee',
              defaultRole: UserRole.committee,
            ),
          2 => PollingScreen(state: state),
          3 => DocumentVaultScreen(state: state),
          _ => ChairmanDashboard(state: state),
        };

      case UserRole.committee:
        return switch (index) {
          1 => ResidentDashboard(state: state),
          2 => PollingScreen(state: state),
          3 => DocumentVaultScreen(state: state),
          _ => ChairmanDashboard(state: state),
        };

      case UserRole.guard:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AppCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.shield_outlined, size: 48, color: AppColors.primaryNavy),
                  AppSpacing.vGapMd,
                  const Text(
                    'Use SocietyOS Guard App',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  AppSpacing.vGapSm,
                  Text(
                    'Security Gatehouse features are available in the dedicated Guard App.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context)),
                  ),
                  AppSpacing.vGapLg,
                  AppButton.primary(
                    label: 'Sign Out',
                    icon: Icons.logout_rounded,
                    onPressed: () => state.logout(),
                  ),
                ],
              ),
            ),
          ),
        );

      case UserRole.accountant:
        return switch (index) {
          1 => AccountantLedgerScreen(state: state),
          _ => AccountantDashboard(state: state),
        };

      case UserRole.admin:
        return switch (index) {
          1 => SuperAdminPortalScreen(state: state),
          _ => SaasAdminDashboard(state: state),
        };
    }
  }

  PreferredSizeWidget _buildHomeAppBar(SocietyState state, bool isDark) {
    final isAdmin = state.currentRole == UserRole.admin;
    final roleLabel = HomeNavConfig.getRoleLabel(state.currentRole);
    final subtitle = state.currentUserName.isNotEmpty
        ? '${state.currentUserName} · $roleLabel'
        : roleLabel;

    return AppBar(
      elevation: 0,
      titleSpacing: AppSpacing.lg,
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.primaryNavy,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.logoUrl != null && state.logoUrl!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: state.logoUrl!.startsWith('data:image')
                  ? Image.memory(
                      base64Decode(state.logoUrl!.split(',').last),
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    )
                  : Image.network(
                      state.logoUrl!,
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isAdmin
                      ? 'SocietyOS Admin'
                      : (state.societyName.isNotEmpty ? state.societyName : 'My Society'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.75)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (state.activeSosAlerts.isNotEmpty)
          IconButton(
            tooltip: 'Emergency in progress',
            icon: const Icon(Icons.emergency_rounded, color: Colors.amberAccent, size: 26),
            onPressed: () => showUserManagementSheet(context, state),
          ),
        DemoRibbonBadge(state: state),
        Padding(
          padding: const EdgeInsets.only(right: 14, left: 4),
          child: InkWell(
            onTap: () => showUserManagementSheet(context, state),
            borderRadius: AppRadii.borderFull,
            child: AppAvatar(
              name: state.currentUserName,
              radius: 18,
              hasBorder: true,
              backgroundColor: AppColors.accentTeal,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;

    // Direct unauthenticated users to the SMS OTP Sign In Screen
    if (!state.isLoggedIn) {
      if (state.hasConnectionError && !state.isDemoActive) {
        return ConnectionErrorView(state: state);
      }
      return SignInScreen(state: state);
    }

    if (state.hasConnectionError && !state.isDemoActive) {
      return ConnectionErrorView(state: state);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = context.isWide;
    final navItems = state.isCaAuditor
        ? HomeNavConfig.getCaNavItems()
        : HomeNavConfig.getNavItemsForRole(state.currentRole);
    final safeIndex = _currentIndex < navItems.length ? _currentIndex : 0;
    final hasNav = navItems.length > 1;
    final body = _buildBodyForRole(state.currentRole, safeIndex);

    return Scaffold(
      // Other tabs render their own titled app bar, so the shell bar is only shown on Home.
      appBar: safeIndex == 0 ? _buildHomeAppBar(state, isDark) : null,
      body: isWide && hasNav
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: safeIndex,
                  onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
                  labelType: NavigationRailLabelType.all,
                  backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
                  selectedIconTheme: const IconThemeData(color: AppColors.accentTeal),
                  selectedLabelTextStyle: const TextStyle(
                    color: AppColors.accentTeal,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  unselectedLabelTextStyle: TextStyle(
                    color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                    fontSize: 12,
                  ),
                  destinations: navItems
                      .map(
                        (item) => NavigationRailDestination(
                          icon: item.icon,
                          selectedIcon: item.activeIcon,
                          label: Text(item.label ?? ''),
                        ),
                      )
                      .toList(),
                ),
                VerticalDivider(
                  thickness: 1,
                  width: 1,
                  color: isDark ? AppColors.borderDark : AppColors.borderLight,
                ),
                Expanded(child: ResponsiveContainer(child: body)),
              ],
            )
          : body,
      bottomNavigationBar: isWide || !hasNav
          ? null
          : BottomNavigationBar(
              currentIndex: safeIndex,
              onTap: (idx) => setState(() => _currentIndex = idx),
              type: BottomNavigationBarType.fixed,
              items: navItems,
            ),
    );
  }
}
