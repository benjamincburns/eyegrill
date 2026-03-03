import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:eyegrill/providers/grilleye_provider.dart';
import 'package:eyegrill/providers/alarm_manager.dart';
import 'package:eyegrill/utils/app_theme.dart';
import 'package:eyegrill/utils/glass_card.dart';
import 'package:eyegrill/utils/temperature_utils.dart';

class ProbeDetailScreen extends StatefulWidget {
  final int probeIndex;

  const ProbeDetailScreen({super.key, required this.probeIndex});

  @override
  State<ProbeDetailScreen> createState() => _ProbeDetailScreenState();
}

class _ProbeDetailScreenState extends State<ProbeDetailScreen> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<GrillEyeProvider>(context, listen: false);
    _nameController.text = provider.getProbeName(widget.probeIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Probe Details"),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => _showRenameDialog(context),
          ),
        ],
      ),
      body: Consumer2<GrillEyeProvider, AlarmManager>(
        builder: (context, provider, alarmManager, child) {
          final reading = provider.state.readings.firstWhere(
            (r) => r.index == widget.probeIndex,
            orElse: () =>
                throw Exception("Probe not found"), // Simplification for demo
          );
          final alarmConfig = alarmManager.getConfig(widget.probeIndex);
          final probeName = provider.getProbeName(widget.probeIndex);

          if (!reading.hasData) {
            return Center(
              child: Text(
                "Probe ${widget.probeIndex + 1} unplugged",
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              Text(
                probeName,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),

              // Temperature Display
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    "${TemperatureUtils.displayTemp(reading.currentTemperature, provider.isFahrenheit)}",
                    style: Theme.of(context).textTheme.displayLarge?.copyWith(
                      color: AppTheme.accentOrange,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    provider.isFahrenheit ? "°F" : "°C",
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Chart
              _buildChartSection(context, provider),

              const SizedBox(height: 32),

              // Alarm Settings
              _buildAlarmSettingsCard(context, alarmConfig, alarmManager),
            ],
          );
        },
      ),
    );
  }

  void _showRenameDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Rename Probe"),
        content: TextField(
          controller: _nameController,
          decoration: const InputDecoration(hintText: "E.g., Brisket, Oven"),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              Provider.of<GrillEyeProvider>(
                context,
                listen: false,
              ).setProbeName(widget.probeIndex, _nameController.text);
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  Widget _buildChartSection(BuildContext context, GrillEyeProvider provider) {
    final spots = provider.getHistory(widget.probeIndex);

    // Ensure we have at least 2 points to draw a line, otherwise fl_chart might throw
    final displaySpots = spots.length > 1
        ? spots
        : [const FlSpot(0, 0), const FlSpot(1, 0)];

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            gridData: const FlGridData(
              show: true,
              drawVerticalLine: true,
              horizontalInterval: 20,
            ),
            titlesData: FlTitlesData(
              show: true,
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: 60000, // Show roughly 1 minute intervals
                  getTitlesWidget: (value, meta) {
                    final date = DateTime.fromMillisecondsSinceEpoch(
                      value.toInt(),
                    );
                    final hours = date.hour.toString().padLeft(2, '0');
                    final minutes = date.minute.toString().padLeft(2, '0');
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        "$hours:$minutes",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 20,
                  reservedSize: 42,
                  getTitlesWidget: (value, meta) {
                    return Text(
                      "${value.toInt()}°",
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    );
                  },
                ),
              ),
            ),
            borderData: FlBorderData(
              show: true,
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.2),
                ),
                left: BorderSide(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.2),
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                tooltipBgColor: Theme.of(context).colorScheme.surface,
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((LineBarSpot touchedSpot) {
                    final date = DateTime.fromMillisecondsSinceEpoch(
                      touchedSpot.x.toInt(),
                    );
                    final hours = date.hour.toString().padLeft(2, '0');
                    final minutes = date.minute.toString().padLeft(2, '0');
                    final temp = touchedSpot.y.toInt();

                    return LineTooltipItem(
                      "$hours:$minutes\n",
                      Theme.of(context).textTheme.bodySmall!.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                      children: [
                        TextSpan(
                          text: "$temp°",
                          style: Theme.of(context).textTheme.bodyMedium!
                              .copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.accentOrange,
                              ),
                        ),
                      ],
                    );
                  }).toList();
                },
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: displaySpots,
                isCurved: true,
                color: AppTheme.accentOrange,
                barWidth: 4,
                isStrokeCapRound: true,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  color: AppTheme.accentOrange.withValues(alpha: 0.2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAlarmSettingsCard(
    BuildContext context,
    ProbeAlarmConfig config,
    AlarmManager manager,
  ) {
    final provider = Provider.of<GrillEyeProvider>(context, listen: false);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Smart Alarms",
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const Divider(height: 32),

          // Target Temp Selector
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Target Temperature"),
            subtitle: Text(
              config.targetTemperature == null
                  ? "Not set"
                  : "${TemperatureUtils.displayTemp(config.targetTemperature!, provider.isFahrenheit)}°",
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (config.targetTemperature != null)
                  IconButton(
                    icon: const Icon(Icons.clear, color: Colors.grey),
                    onPressed: () {
                      manager.updateConfig(
                        config.copyWith(targetTemperature: null),
                      );
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.edit, color: AppTheme.accentOrange),
                  onPressed: () {
                    _showTempPickerDialog(
                      context,
                      "Target Temp",
                      config.targetTemperature,
                      provider.isFahrenheit,
                      (val) {
                        manager.updateConfig(
                          config.copyWith(targetTemperature: val),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),

          // Drop Temp Selector (Ambient)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Drop Alarm (Fire out)"),
            subtitle: Text(
              config.dropTemperatureWarning == null
                  ? "Not set"
                  : "Alarm below ${TemperatureUtils.displayTemp(config.dropTemperatureWarning!, provider.isFahrenheit)}°",
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (config.dropTemperatureWarning != null)
                  IconButton(
                    icon: const Icon(Icons.clear, color: Colors.grey),
                    onPressed: () {
                      manager.updateConfig(
                        config.copyWith(dropTemperatureWarning: null),
                      );
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.edit, color: AppTheme.accentBlue),
                  onPressed: () {
                    _showTempPickerDialog(
                      context,
                      "Drop Temp",
                      config.dropTemperatureWarning,
                      provider.isFahrenheit,
                      (val) {
                        manager.updateConfig(
                          config.copyWith(dropTemperatureWarning: val),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showTempPickerDialog(
    BuildContext context,
    String title,
    int? currentValC,
    bool isFahrenheit,
    Function(int?) onSave,
  ) {
    int initialValDisplay = currentValC ?? 55;
    if (isFahrenheit && currentValC != null) {
      initialValDisplay = TemperatureUtils.cToF(currentValC);
    }

    final TextEditingController textController = TextEditingController(
      text: initialValDisplay.toString(),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: textController,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: Theme.of(context).textTheme.displaySmall,
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                suffixText: isFahrenheit ? "°F" : "°C",
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              onSave(null); // Clear
              Navigator.pop(context);
            },
            child: const Text("Clear"),
          ),
          TextButton(
            onPressed: () {
              final parsed = int.tryParse(textController.text);
              if (parsed != null) {
                int celciusToSave = parsed;
                if (isFahrenheit) {
                  celciusToSave = TemperatureUtils.fToC(parsed);
                }
                onSave(celciusToSave);
              }
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }
}
