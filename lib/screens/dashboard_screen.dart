import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:eyegrill/models/device_state.dart';
import 'package:eyegrill/providers/grilleye_provider.dart';
import 'package:eyegrill/screens/settings_screen.dart';
import 'package:eyegrill/widgets/probe_card.dart';
import 'package:eyegrill/services/background_client_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    _requestPermissionsAndStartService();
  }

  Future<void> _requestPermissionsAndStartService() async {
    // Request required permissions for Bluetooth and Background Services
    await [
      Permission.notification,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();

    // Start the background service after permissions have been checked
    FlutterBackgroundService().startService();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("EyeGrill"),
        actions: [
          Consumer<GrillEyeProvider>(
            builder: (context, provider, _) {
              if (provider.state.connectionState ==
                  DeviceConnectionState.connected) {
                return IconButton(
                  icon: const Icon(Icons.power_settings_new),
                  tooltip: 'Disconnect & Stop',
                  onPressed: () => _showDisconnectDialog(context, provider),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Consumer<GrillEyeProvider>(
        builder: (context, provider, child) {
          final state = provider.state;

          if (state.connectionState != DeviceConnectionState.connected) {
            return _buildDisconnectedState(
              context,
              provider,
              state.connectionState,
            );
          }

          return _buildDashboard(context, provider);
        },
      ),
    );
  }

  Widget _buildDisconnectedState(
    BuildContext context,
    GrillEyeProvider provider,
    DeviceConnectionState state,
  ) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.bluetooth_disabled,
            size: 80,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 24),
          Text(
            state == DeviceConnectionState.connecting
                ? "Connecting..."
                : "No Device Connected",
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 32),
          if (state != DeviceConnectionState.connecting)
            ElevatedButton(
              onPressed: () => provider.connect(),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                "Connect to GrillEye",
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDashboard(BuildContext context, GrillEyeProvider provider) {
    // Only show cards for probes that are physically plugged in
    // (the simulator or real device flags hasData = true)
    final activeProbes = provider.state.readings
        .where((r) => r.hasData)
        .toList();

    return RefreshIndicator(
      onRefresh: () async => provider.activeConnection.readBattery(),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Active Probes",
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.battery_full,
                        size: 20,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "${provider.state.batteryLevel}%",
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (activeProbes.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Text(
                  "Plug in a probe to start monitoring.",
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  childAspectRatio: 0.85,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final reading = activeProbes[index];
                  return DashboardProbeCard(
                    probeIndex: reading.index,
                    temperature: reading.currentTemperature,
                  );
                }, childCount: activeProbes.length),
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
        ],
      ),
    );
  }

  void _showDisconnectDialog(BuildContext context, GrillEyeProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Disconnect & Stop'),
        content: const Text(
          'This will disconnect from the thermometer and stop background monitoring. '
          'You will not receive temperature alerts until you reconnect.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              final connection = provider.activeConnection;
              if (connection is BackgroundClientService) {
                connection.stopService();
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('DISCONNECT'),
          ),
        ],
      ),
    );
  }
}
