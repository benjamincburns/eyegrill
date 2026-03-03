import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:eyegrill/main.dart';
import 'package:eyegrill/providers/grilleye_provider.dart';
import 'package:eyegrill/providers/alarm_manager.dart';
import 'package:eyegrill/services/background_client_service.dart';
import 'package:eyegrill/services/system_ringtone_service.dart';
import 'package:eyegrill/screens/diagnostics_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: Consumer3<ThemeProvider, GrillEyeProvider, AlarmManager>(
        builder: (context, themeProvider, grillProvider, alarmManager, child) {
          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              _buildSectionHeader(context, "Appearance"),
              ListTile(
                title: const Text("Theme"),
                trailing: DropdownButton<ThemeMode>(
                  value: themeProvider.themeMode,
                  items: const [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text("System Defaults"),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text("Light Mode"),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text("Dark Mode"),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) themeProvider.setThemeMode(val);
                  },
                ),
              ),
              SwitchListTile(
                title: const Text("Use Fahrenheit (°F)"),
                subtitle: const Text(
                  "Display temperatures in Fahrenheit instead of Celsius",
                ),
                value: grillProvider.isFahrenheit,
                onChanged: (val) => grillProvider.setFahrenheit(val),
              ),
              const Divider(),

              _buildSectionHeader(context, "Audio & Alarms"),
              if (SystemRingtoneService.isSupported)
                ListTile(
                  title: const Text("Alarm Sound"),
                  subtitle: Text(alarmManager.selectedSoundTitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showAlarmSoundPicker(context, alarmManager),
                ),
              SwitchListTile(
                title: const Text("Override Silent Mode"),
                subtitle: const Text(
                  "Play critical alarms even if the phone's physical ringer is muted or DND is active.",
                ),
                value: alarmManager.overrideSilentMode,
                onChanged: (val) => alarmManager.setOverrideSilentMode(val),
              ),
              const Divider(),

              _buildSectionHeader(context, "Testing & Diagnostics"),
              ListTile(
                title: const Text("View Comms Log"),
                subtitle: const Text(
                  "Raw Bluetooth byte traffic and application logs",
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DiagnosticsScreen()),
                ),
              ),
              SwitchListTile(
                title: const Text("Enable Device Simulator"),
                subtitle: const Text(
                  "Disconnect from real hardware and use mock sensors to test alarms and UI states.",
                ),
                value: grillProvider.isSimulatorActive,
                onChanged: (val) {
                  grillProvider.toggleSimulator(val);
                },
              ),

              if (grillProvider.isSimulatorActive) ...[
                const SizedBox(height: 24),
                _buildSimulatorControlPanel(
                  context,
                  grillProvider.activeConnection as BackgroundClientService,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16.0, bottom: 8.0, left: 16.0),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).primaryColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _showAlarmSoundPicker(BuildContext context, AlarmManager alarmManager) {
    showDialog(
      context: context,
      builder: (context) => _AlarmSoundPickerDialog(alarmManager: alarmManager),
    );
  }

  // A dedicated control panel accessible only when the simulator is running
  Widget _buildSimulatorControlPanel(
    BuildContext context,
    BackgroundClientService simService,
  ) {
    return Card(
      color: Theme.of(context).colorScheme.error.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Simulator Control Panel",
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            ElevatedButton.icon(
              icon: const Icon(Icons.bluetooth_disabled),
              label: const Text("Force Drop Connection"),
              onPressed: () => simService.simulateDropConnection(),
            ),

            const SizedBox(height: 16),
            const Text("Arbitrary Temperature Injection:"),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton(
                  child: const Text("Probe 1 -> 50°"),
                  onPressed: () => simService.simulateTemperatureSpike(0, 50),
                ),
                TextButton(
                  child: const Text("Probe 2 -> 200°"),
                  onPressed: () => simService.simulateTemperatureSpike(1, 200),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.cable),
              label: const Text("Unplug Probe 1"),
              onPressed: () => simService.simulateUnplugProbe(0),
            ),
          ],
        ),
      ),
    );
  }
}

/// A stateful dialog that loads system alarm sounds and lets the user pick one.
class _AlarmSoundPickerDialog extends StatefulWidget {
  final AlarmManager alarmManager;

  const _AlarmSoundPickerDialog({required this.alarmManager});

  @override
  State<_AlarmSoundPickerDialog> createState() =>
      _AlarmSoundPickerDialogState();
}

class _AlarmSoundPickerDialogState extends State<_AlarmSoundPickerDialog> {
  List<SystemRingtone>? _sounds;
  String? _selectedUri;
  String _selectedTitle = 'Device Default';
  String? _previewingUri;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _selectedUri = widget.alarmManager.selectedSoundUri;
    _selectedTitle = widget.alarmManager.selectedSoundTitle;
    _loadSounds();
  }

  @override
  void dispose() {
    SystemRingtoneService.stopPreview();
    super.dispose();
  }

  Future<void> _loadSounds() async {
    final sounds = await SystemRingtoneService.getAlarmSounds();
    if (mounted) {
      setState(() {
        if (sounds.isEmpty) {
          _loadError = true;
        } else {
          _sounds = sounds;
        }
      });
    }
  }

  void _onPreviewTap(SystemRingtone ringtone) {
    if (_previewingUri == ringtone.uri) {
      // Stop if already previewing this one
      SystemRingtoneService.stopPreview();
      setState(() => _previewingUri = null);
    } else {
      SystemRingtoneService.previewSound(ringtone.uri);
      setState(() => _previewingUri = ringtone.uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Choose Alarm Sound"),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: _buildContent(),
      ),
      actions: [
        TextButton(
          onPressed: () {
            SystemRingtoneService.stopPreview();
            Navigator.of(context).pop();
          },
          child: const Text("CANCEL"),
        ),
        FilledButton(
          onPressed: () async {
            SystemRingtoneService.stopPreview();
            await widget.alarmManager.setAlarmSound(
              _selectedUri,
              _selectedTitle,
            );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text("SAVE"),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (_loadError) {
      return const Center(child: Text("Could not load system sounds."));
    }
    if (_sounds == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView.builder(
      shrinkWrap: true,
      itemCount: _sounds!.length,
      itemBuilder: (context, index) {
        final ringtone = _sounds![index];
        // The first item "Device Default" uses null URI for selection
        final isDeviceDefault = index == 0;
        final isSelected = isDeviceDefault
            ? _selectedUri == null
            : _selectedUri == ringtone.uri;
        final isPreviewing = _previewingUri == ringtone.uri;

        return ListTile(
          leading: Radio<String?>(
            value: isDeviceDefault ? null : ringtone.uri,
            groupValue: _selectedUri,
            onChanged: (val) {
              setState(() {
                _selectedUri = val;
                _selectedTitle = ringtone.title;
              });
            },
          ),
          title: Text(
            ringtone.title,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          trailing: IconButton(
            icon: Icon(
              isPreviewing ? Icons.stop_circle : Icons.play_circle_outline,
              color: isPreviewing
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            onPressed: () => _onPreviewTap(ringtone),
          ),
          onTap: () {
            setState(() {
              _selectedUri = isDeviceDefault ? null : ringtone.uri;
              _selectedTitle = ringtone.title;
            });
          },
        );
      },
    );
  }
}
