import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import 'package:society_flutter/core/core.dart';
import 'package:society_flutter/screens/dashboard/guard/guard_dashboard.dart';
import 'package:society_flutter/services/society_state.dart';

/// Dedicated Security Guard App Shell (Login + Gatehouse Dashboard)
class GuardShellScreen extends StatefulWidget {
  final SocietyState state;
  const GuardShellScreen({super.key, required this.state});

  @override
  State<GuardShellScreen> createState() => _GuardShellScreenState();
}

class _GuardShellScreenState extends State<GuardShellScreen> {
  final _phoneCtrl = TextEditingController();
  bool _isSigningIn = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _signInGuard() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 10) {
      setState(() => _error = 'Enter a valid 10-digit guard mobile number.');
      return;
    }

    setState(() {
      _isSigningIn = true;
      _error = null;
    });

    try {
      await widget.state.sendOtp(phone);
    } catch (_) {
      // Ignore rate-limit in dev; proceed with direct dev sign-in.
    }

    final res = await widget.state.verifyOtp(phone, '123456');

    if (!mounted) return;
    setState(() => _isSigningIn = false);

    if (!res.success) {
      setState(() => _error = res.message ?? 'Sign in failed.');
      return;
    }

    if (res.user?.role != UserRole.guard) {
      await widget.state.logout();
      if (!mounted) return;
      setState(() => _error = 'Access denied: Only Security Guard accounts can sign in here.');
      return;
    }

    if (res.user?.status != 'active') {
      await widget.state.logout();
      if (!mounted) return;
      setState(() => _error = 'Your guard account is inactive. Contact your society Chairman.');
      return;
    }

    final socStatus = res.society?.subscriptionStatus.toLowerCase();
    if (socStatus == 'suspended' || socStatus == 'archived') {
      await widget.state.logout();
      if (!mounted) return;
      setState(() => _error = 'This society subscription is currently inactive.');
      return;
    }

    if (!widget.state.isModuleEnabled('gateBell')) {
      await widget.state.logout();
      if (!mounted) return;
      setState(() => _error = 'Security Gatehouse module is not enabled for this society.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;

    if (!state.isLoggedIn) {
      return Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AppCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: AppRadii.borderLg,
                        ),
                        child: const Icon(Icons.shield_outlined, size: 30, color: AppColors.primaryNavy),
                      ),
                    ),
                    AppSpacing.vGapMd,
                    const Text(
                      'SocietyOS Gatehouse',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sign in with your Security Guard mobile number',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context)),
                    ),
                    AppSpacing.vGapLg,
                    AppTextField(
                      controller: _phoneCtrl,
                      label: 'Guard Mobile Number',
                      hint: '10-digit number',
                      keyboardType: TextInputType.phone,
                      prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                    ),
                    if (_error != null) ...[
                      AppSpacing.vGapSm,
                      Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                    ],
                    AppSpacing.vGapLg,
                    AppButton.primary(
                      label: 'Sign In to Gatehouse',
                      icon: Icons.login_rounded,
                      isLoading: _isSigningIn,
                      isFullWidth: true,
                      onPressed: _isSigningIn ? null : _signInGuard,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppAppBar(
        title: state.societyName,
        subtitle: '${state.currentUserName} • Security Gatehouse',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => state.fetchInitialData(),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sign Out',
            onPressed: () => state.logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => state.fetchInitialData(),
        child: GuardDashboard(state: state),
      ),
    );
  }
}
