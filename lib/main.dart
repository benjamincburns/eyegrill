import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:eyegrill/utils/app_theme.dart';
import 'package:eyegrill/providers/diagnostics_provider.dart';
import 'package:eyegrill/providers/alarm_manager.dart';
import 'package:eyegrill/providers/grilleye_provider.dart';
import 'package:eyegrill/screens/dashboard_screen.dart';
import 'package:eyegrill/services/background_client_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:eyegrill/services/background_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeBackgroundService();

  final prefs = await SharedPreferences.getInstance();
  final themeModeIndex = prefs.getInt('themeMode') ?? 0;
  final ThemeMode initialTheme = ThemeMode.values[themeModeIndex];

  runApp(EyeGrillApp(initialTheme: initialTheme, prefs: prefs));
}

class ThemeProvider with ChangeNotifier {
  ThemeMode _themeMode;
  final SharedPreferences prefs;

  ThemeProvider(this._themeMode, this.prefs);

  ThemeMode get themeMode => _themeMode;

  void setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await prefs.setInt('themeMode', mode.index);
    notifyListeners();
  }
}

class EyeGrillApp extends StatelessWidget {
  final ThemeMode initialTheme;
  final SharedPreferences prefs;

  const EyeGrillApp({
    super.key,
    required this.initialTheme,
    required this.prefs,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(initialTheme, prefs),
        ),
        ChangeNotifierProvider(create: (_) => DiagnosticsProvider()),
        ChangeNotifierProvider(create: (_) => AlarmManager()..init()),
        ChangeNotifierProxyProvider2<
          DiagnosticsProvider,
          AlarmManager,
          GrillEyeProvider
        >(
          create: (context) => GrillEyeProvider(
            Provider.of<DiagnosticsProvider>(context, listen: false),
            Provider.of<AlarmManager>(context, listen: false),
          ),
          update: (_, diagnostics, alarmManager, previousProvider) =>
              previousProvider ?? GrillEyeProvider(diagnostics, alarmManager),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'EyeGrill',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            home: const DashboardScreen(),
            builder: (context, child) {
              return _AlarmBannerWrapper(child: child!);
            },
          );
        },
      ),
    );
  }
}

/// Wraps the entire app to show a dismiss banner when the alarm is active.
class _AlarmBannerWrapper extends StatelessWidget {
  final Widget child;
  const _AlarmBannerWrapper({required this.child});

  @override
  Widget build(BuildContext context) {
    return Consumer2<AlarmManager, GrillEyeProvider>(
      builder: (context, alarmManager, grillProvider, _) {
        return Column(
          children: [
            if (alarmManager.isAlarming)
              Material(
                child: InkWell(
                  onTap: () {
                    // Dismiss on both foreground and background
                    alarmManager.dismissAlarm();
                    final connection = grillProvider.activeConnection;
                    if (connection is BackgroundClientService) {
                      connection.dismissAlarm();
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 8,
                      bottom: 12,
                      left: 16,
                      right: 16,
                    ),
                    decoration: BoxDecoration(color: Colors.red.shade700),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.alarm_on,
                          color: Colors.white,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            alarmManager.alarmReason.isNotEmpty
                                ? '${alarmManager.alarmReason.toUpperCase()}\nTAP TO DISMISS'
                                : 'ALARM — TAP TO DISMISS',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.close, color: Colors.white, size: 22),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(child: child),
          ],
        );
      },
    );
  }
}
