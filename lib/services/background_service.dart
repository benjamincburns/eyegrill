import 'dart:async';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:eyegrill/providers/grilleye_provider.dart';
import 'package:eyegrill/providers/alarm_manager.dart';
import 'package:eyegrill/providers/diagnostics_provider.dart';
import 'package:eyegrill/models/device_state.dart';
import 'package:eyegrill/services/simulator_service.dart';

Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  const AndroidNotificationChannel foregroundChannel =
      AndroidNotificationChannel(
        'eyegrill_foreground',
        'EyeGrill Active Connection',
        description: 'This notification keeps the Bluetooth scanning alive.',
        importance: Importance.low,
      );

  const AndroidNotificationChannel alertChannel = AndroidNotificationChannel(
    'eyegrill_alerts',
    'EyeGrill Alerts',
    description: 'Connection loss and other important alerts.',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  final androidPlugin = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  await androidPlugin?.createNotificationChannel(foregroundChannel);
  await androidPlugin?.createNotificationChannel(alertChannel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'eyegrill_foreground',
      initialNotificationTitle: 'EyeGrill Service',
      initialNotificationContent: 'Monitoring temperatures...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  final diagnostics = DiagnosticsProvider();
  final alarmManager = AlarmManager();
  await alarmManager.init(isBackground: true);

  final provider = GrillEyeProvider(
    diagnostics,
    alarmManager,
    isBackground: true,
  );
  await provider.toggleSimulator(false); // Make sure it uses real BLE
  await provider.connect();

  // Auto-reconnect logic: when connection drops, wait and retry
  bool isReconnecting = false;
  bool serviceStopping = false;

  provider.addListener(() {
    final state = provider.state;

    // Broadcast state changes to UI
    service.invoke('stateUpdate', {'state': state.toJson()});

    // Auto-reconnect when connection drops unexpectedly
    if (!serviceStopping &&
        state.connectionState == DeviceConnectionState.disconnected &&
        !isReconnecting) {
      isReconnecting = true;

      // Show a notification about the disconnect
      flutterLocalNotificationsPlugin.show(
        id: 889,
        title: '⚠️ EyeGrill Disconnected',
        body: 'Connection lost. Reconnecting in 5 seconds...',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'eyegrill_alerts',
            'EyeGrill Alerts',
            icon: 'ic_bg_service_small',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );

      Future.delayed(const Duration(seconds: 5), () async {
        if (!serviceStopping) {
          diagnostics.log('Auto-reconnecting...', severity: LogSeverity.info);
          await provider.connect();
          // Dismiss the disconnect notification after reconnecting
          flutterLocalNotificationsPlugin.cancel(id: 889);
        }
        isReconnecting = false;
      });
    }
  });

  // Listen for stopService command from the UI
  service.on('stopService').listen((_) async {
    serviceStopping = true;
    await provider.disconnect();
    // Cancel all notifications
    await flutterLocalNotificationsPlugin.cancel(id: 888);
    await flutterLocalNotificationsPlugin.cancel(id: 889);
    await service.stopSelf();
  });

  // Listen for commands from UI
  service.on('connect').listen((_) => provider.connect());
  service.on('disconnect').listen((_) => provider.disconnect());
  service.on('dismissAlarm').listen((_) => alarmManager.dismissAlarm());
  service
      .on('enableRealtimeTemperatures')
      .listen((_) => provider.activeConnection.enableRealtimeTemperatures());
  service
      .on('readBattery')
      .listen((_) => provider.activeConnection.readBattery());
  service
      .on('sendSilenceCommand')
      .listen((_) => provider.activeConnection.sendSilenceCommand());
  service
      .on('factoryReset')
      .listen((_) => provider.activeConnection.factoryReset());

  service.on('setUnitPreference').listen((event) {
    if (event != null && event['isFahrenheit'] != null) {
      provider.activeConnection.setUnitPreference(
        isFahrenheit: event['isFahrenheit'],
      );
    }
  });

  service.on('toggleSimulator').listen((event) {
    if (event != null && event['enable'] != null) {
      provider.toggleSimulator(event['enable']);
    }
  });

  // Simulator Proxy Command Listeners
  service.on('simulateDropConnection').listen((_) {
    if (provider.activeConnection is SimulatorService) {
      (provider.activeConnection as SimulatorService).simulateDropConnection();
    }
  });

  service.on('simulateTemperatureSpike').listen((event) {
    if (provider.activeConnection is SimulatorService && event != null) {
      (provider.activeConnection as SimulatorService).simulateTemperatureSpike(
        event['index'],
        event['temp'],
      );
    }
  });

  service.on('simulateUnplugProbe').listen((event) {
    if (provider.activeConnection is SimulatorService && event != null) {
      (provider.activeConnection as SimulatorService).simulateUnplugProbe(
        event['index'],
      );
    }
  });

  Timer.periodic(const Duration(seconds: 1), (timer) async {
    // 1. Evaluate alarms headless first
    final tempMap = <int, int>{};
    final nameMap = <int, String>{};
    for (var r in provider.state.readings) {
      if (r.hasData) {
        tempMap[r.index] = r.currentTemperature;
        nameMap[r.index] = provider.getProbeName(r.index);
      }
    }
    await alarmManager.loadConfigs();
    alarmManager.checkAlarms(tempMap, probeNames: nameMap);

    // 2. Update Android Foreground Notification
    if (service is AndroidServiceInstance) {
      if (await service.isForegroundService()) {
        final state = provider.state;

        List<String> probeTemps = [];
        for (var r in state.readings) {
          if (r.hasData) {
            probeTemps.add(
              "${provider.getProbeName(r.index)}: ${r.currentTemperature}°",
            );
          }
        }

        String bodyText = probeTemps.isEmpty
            ? 'No probes connected'
            : probeTemps.join(' | ');

        if (alarmManager.isAlarming && alarmManager.alarmReason.isNotEmpty) {
          bodyText = '⚠️ ${alarmManager.alarmReason}\n$bodyText';
        } else if (alarmManager.isAlarming) {
          bodyText = '⚠️ ALARM ACTIVE\n$bodyText';
        }

        flutterLocalNotificationsPlugin.show(
          id: 888,
          title: alarmManager.isAlarming
              ? '⚠️ EyeGrill ALARM!'
              : 'EyeGrill Monitoring 🔋 ${state.batteryLevel}%',
          body: bodyText,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'eyegrill_foreground',
              'EyeGrill Active Connection',
              icon: 'ic_bg_service_small',
              ongoing: true,
              styleInformation: BigTextStyleInformation(bodyText),
            ),
          ),
        );
      }
    }
  });
}

// Global reference for the background isolate
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();
