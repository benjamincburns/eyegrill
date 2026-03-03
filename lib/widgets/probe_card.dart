import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:eyegrill/providers/grilleye_provider.dart';
import 'package:eyegrill/providers/alarm_manager.dart';
import 'package:eyegrill/utils/glass_card.dart';
import 'package:eyegrill/utils/app_theme.dart';
import 'package:eyegrill/utils/temperature_utils.dart';
import 'package:eyegrill/screens/probe_detail_screen.dart';

class DashboardProbeCard extends StatelessWidget {
  final int probeIndex;
  final int temperature;

  const DashboardProbeCard({
    super.key,
    required this.probeIndex,
    required this.temperature,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<GrillEyeProvider>(context);
    final alarmManager = Provider.of<AlarmManager>(context);

    final probeName = provider.getProbeName(probeIndex);
    final alarmConfig = alarmManager.getConfig(probeIndex);

    bool isAlarming = false;
    Color accentColor = AppTheme.accentOrange;

    if (alarmConfig.targetTemperature != null &&
        temperature >= alarmConfig.targetTemperature!) {
      isAlarming = true;
      accentColor = AppTheme.accentCrimson;
    }
    if (alarmConfig.dropTemperatureWarning != null &&
        temperature <= alarmConfig.dropTemperatureWarning!) {
      isAlarming = true; // Dropped too low
      accentColor = AppTheme.accentBlue;
    }

    return GlassCard(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProbeDetailScreen(probeIndex: probeIndex),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  probeName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (alarmConfig.targetTemperature != null ||
                  alarmConfig.dropTemperatureWarning != null)
                Icon(
                  isAlarming
                      ? Icons.notifications_active
                      : Icons.notifications_none,
                  size: 16,
                  color: isAlarming
                      ? accentColor
                      : Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.5),
                ),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "${TemperatureUtils.displayTemp(temperature, provider.isFahrenheit)}",
                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isAlarming
                      ? accentColor
                      : Theme.of(context).colorScheme.onSurface,
                  height: 1.0,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0, left: 2.0),
                child: Text(
                  provider.isFahrenheit ? "°F" : "°C",
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          if (alarmConfig.targetTemperature != null)
            Text(
              "Target: ${TemperatureUtils.displayTemp(alarmConfig.targetTemperature!, provider.isFahrenheit)}°",
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            )
          else
            Text(
              "No Target set",
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.3),
              ),
            ),
        ],
      ),
    );
  }
}
