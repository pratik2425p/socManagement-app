import 'package:flutter/material.dart';
import 'package:society_client/society_client.dart';
import 'package:serverpod_flutter/serverpod_flutter.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';

import 'package:society_flutter/core/theme/app_scroll_behavior.dart';
import 'package:society_flutter/core/utils/navigation_service.dart';
import 'package:society_flutter/services/data/server_data_source.dart';
import 'package:society_flutter/services/realtime_service.dart';
import 'package:society_flutter/services/society_state.dart';
import 'package:society_flutter/theme/app_theme.dart';

import 'guard_app.dart';

late final Client client;
late final SocietyState guardSocietyState;
late final RealtimeService guardRealtimeService;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final serverUrl = await getServerUrl();

  client = Client(serverUrl)
    ..connectivityMonitor = FlutterConnectivityMonitor()
    ..authSessionManager = FlutterAuthSessionManager();

  guardSocietyState = SocietyState(
    dataSource: ServerDataSource(client),
    client: client,
  );
  await guardSocietyState.restoreWebSession();

  guardRealtimeService = RealtimeService(
    client: client,
    state: guardSocietyState,
  )..init();

  runApp(const GuardRootApp());
}

class GuardRootApp extends StatelessWidget {
  const GuardRootApp({super.key});

  ThemeData _themed(ThemeData base, Color? brand) {
    if (brand == null) return base;
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(primary: brand),
      appBarTheme: base.appBarTheme.copyWith(backgroundColor: brand),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: guardSocietyState,
      builder: (context, _) {
        final brand = guardSocietyState.brandColor;
        return MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          navigatorKey: NavigationService.navigatorKey,
          title: guardSocietyState.societyName.isNotEmpty
              ? '${guardSocietyState.societyName} Guard'
              : 'SocietyOS Guard',
          debugShowCheckedModeBanner: false,
          theme: _themed(AppTheme.lightTheme, brand),
          darkTheme: _themed(AppTheme.darkTheme, brand),
          themeMode: ThemeMode.system,
          home: GuardShellScreen(state: guardSocietyState),
        );
      },
    );
  }
}
