import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import '../../core/core.dart';
import '../../services/society_state.dart';

/// Parking & Vehicle Pass + Domestic Staff (Maid/Driver) Passbook & Alerts
class ParkingAndStaffScreen extends StatefulWidget {
  final SocietyState state;
  final int initialTab;
  const ParkingAndStaffScreen({super.key, required this.state, this.initialTab = 0});

  @override
  State<ParkingAndStaffScreen> createState() => _ParkingAndStaffScreenState();
}

class _ParkingAndStaffScreenState extends State<ParkingAndStaffScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  // Vehicle form
  final _vehNoCtrl = TextEditingController();
  final _slotCtrl = TextEditingController();
  String _vehType = '4W Car';
  bool _savingVeh = false;

  // Staff form
  final _staffNameCtrl = TextEditingController();
  final _staffRoleCtrl = TextEditingController(text: 'Maid');
  final _passcodeCtrl = TextEditingController();
  bool _savingStaff = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
    widget.state.loadAuditLogs();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _vehNoCtrl.dispose();
    _slotCtrl.dispose();
    _staffNameCtrl.dispose();
    _staffRoleCtrl.dispose();
    _passcodeCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _parseLogs(String action) {
    final items = <Map<String, dynamic>>[];
    for (final log in widget.state.auditLogs) {
      if (log.action == action) {
        try {
          final m = jsonDecode(log.description) as Map<String, dynamic>;
          items.add(m);
        } catch (_) {}
      }
    }
    return items;
  }

  Future<void> _addVehicle() async {
    final vehNo = _vehNoCtrl.text.trim().toUpperCase();
    final slot = _slotCtrl.text.trim().toUpperCase();
    if (vehNo.length < 4) {
      AppSnackbar.showError(context, 'Enter valid vehicle registration number.');
      return;
    }
    setState(() => _savingVeh = true);
    await widget.state.recordAuditEvent(
      category: AuditCategory.gateSecurity,
      action: 'VEHICLE_REGISTERED',
      target: widget.state.currentFlat,
      description: jsonEncode({
        'vehicleNo': vehNo,
        'type': _vehType,
        'slot': slot.isNotEmpty ? slot : 'Unassigned',
        'flat': widget.state.currentFlat,
      }),
    );
    if (!mounted) return;
    _vehNoCtrl.clear();
    _slotCtrl.clear();
    setState(() => _savingVeh = false);
    AppSnackbar.showSuccess(context, 'Vehicle $vehNo registered.');
  }

  Future<void> _addStaff() async {
    final name = _staffNameCtrl.text.trim();
    final role = _staffRoleCtrl.text.trim();
    final code = _passcodeCtrl.text.trim();
    if (name.isEmpty || code.length < 4) {
      AppSnackbar.showError(context, 'Enter staff name and 4-digit passcode.');
      return;
    }
    setState(() => _savingStaff = true);
    await widget.state.recordAuditEvent(
      category: AuditCategory.gateSecurity,
      action: 'DOMESTIC_STAFF_ADDED',
      target: widget.state.currentFlat,
      description: jsonEncode({
        'name': name,
        'role': role.isNotEmpty ? role : 'Staff',
        'passcode': code,
        'flat': widget.state.currentFlat,
      }),
    );
    if (!mounted) return;
    _staffNameCtrl.clear();
    _passcodeCtrl.clear();
    setState(() => _savingStaff = false);
    AppSnackbar.showSuccess(context, 'Staff pass created for $name.');
  }

  Future<void> _logStaffArrival(Map<String, dynamic> staff) async {
    await widget.state.publishNotice(
      title: 'Staff Arrival: ${staff['name']}',
      content: '[FLATS: ${staff['flat']}]\n${staff['name']} (${staff['role']}) has arrived at the gate.',
      category: 'Security & Gate',
      priority: 'Urgent',
    );
    if (mounted) {
      AppSnackbar.showSuccess(context, 'Arrival alert sent to Flat ${staff['flat']}!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicles = _parseLogs('VEHICLE_REGISTERED');
    final staffList = _parseLogs('DOMESTIC_STAFF_ADDED');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Parking & Domestic Staff', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(icon: Icon(Icons.directions_car_outlined), text: 'Parking & Vehicles'),
            Tab(icon: Icon(Icons.badge_outlined), text: 'Domestic Staff'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          // Tab 1: Parking & Vehicles
          SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ResponsiveContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Register Vehicle Pass', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        AppSpacing.vGapMd,
                        AppTextField(
                          controller: _vehNoCtrl,
                          label: 'Vehicle Number *',
                          hint: 'e.g. MH04AB1234',
                        ),
                        AppSpacing.vGapMd,
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _vehType,
                                decoration: const InputDecoration(labelText: 'Type'),
                                items: const [
                                  DropdownMenuItem(value: '4W Car', child: Text('4W Car')),
                                  DropdownMenuItem(value: '2W Bike', child: Text('2W Bike')),
                                  DropdownMenuItem(value: 'EV', child: Text('EV')),
                                ],
                                onChanged: (v) => setState(() => _vehType = v ?? '4W Car'),
                              ),
                            ),
                            AppSpacing.hGapMd,
                            Expanded(
                              child: AppTextField(
                                controller: _slotCtrl,
                                label: 'Parking Slot',
                                hint: 'e.g. P-12',
                              ),
                            ),
                          ],
                        ),
                        AppSpacing.vGapMd,
                        AppButton.primary(
                          label: 'Save Vehicle Pass',
                          icon: Icons.directions_car_rounded,
                          isLoading: _savingVeh,
                          isFullWidth: true,
                          onPressed: _savingVeh ? null : _addVehicle,
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.vGapLg,
                  Text('Registered Vehicles (${vehicles.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  AppSpacing.vGapSm,
                  if (vehicles.isEmpty)
                    const AppEmptyState(
                      icon: Icons.local_parking_rounded,
                      title: 'No Vehicles Registered',
                      message: 'Register your 2W/4W vehicle to generate a parking pass.',
                    )
                  else
                    ...vehicles.map((v) => AppCard(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: ListTile(
                            leading: const Icon(Icons.directions_car_rounded, color: AppColors.primaryNavy),
                            title: Text('${v['vehicleNo']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('${v['type']} • Flat ${v['flat']} • Slot: ${v['slot']}'),
                            trailing: const AppStatusChip(label: 'ACTIVE', variant: AppStatusVariant.success),
                          ),
                        )),
                ],
              ),
            ),
          ),

          // Tab 2: Domestic Staff
          SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ResponsiveContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Add Maid / Driver / Cook Pass', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        AppSpacing.vGapMd,
                        AppTextField(
                          controller: _staffNameCtrl,
                          label: 'Staff Name *',
                          hint: 'Enter full name',
                        ),
                        AppSpacing.vGapMd,
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: _staffRoleCtrl,
                                label: 'Role',
                                hint: 'Maid / Driver / Cook',
                              ),
                            ),
                            AppSpacing.hGapMd,
                            Expanded(
                              child: AppTextField(
                                controller: _passcodeCtrl,
                                label: '4-Digit Passcode *',
                                hint: 'e.g. 4589',
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                        AppSpacing.vGapMd,
                        AppButton.primary(
                          label: 'Create Staff Pass',
                          icon: Icons.badge_rounded,
                          isLoading: _savingStaff,
                          isFullWidth: true,
                          onPressed: _savingStaff ? null : _addStaff,
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.vGapLg,
                  Text('Daily Staff Directory (${staffList.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  AppSpacing.vGapSm,
                  if (staffList.isEmpty)
                    const AppEmptyState(
                      icon: Icons.badge_outlined,
                      title: 'No Domestic Staff Added',
                      message: 'Add maid, driver, or cook passcodes for gate entry.',
                    )
                  else
                    ...staffList.map((s) => AppCard(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: ListTile(
                            leading: AppAvatar(name: s['name'] ?? 'S', radius: 18),
                            title: Text('${s['name']} (${s['role']})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            subtitle: Text('Flat ${s['flat']} • Passcode: ${s['passcode']}'),
                            trailing: AppButton.text(
                              label: 'Alert Arrival',
                              icon: Icons.notifications_active_outlined,
                              height: 32,
                              onPressed: () => _logStaffArrival(s),
                            ),
                          ),
                        )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
