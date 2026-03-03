import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:eyegrill/providers/diagnostics_provider.dart';

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Comms Log"),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => Provider.of<DiagnosticsProvider>(
              context,
              listen: false,
            ).clear(),
          ),
        ],
      ),
      body: Consumer<DiagnosticsProvider>(
        builder: (context, provider, child) {
          if (provider.logs.isEmpty) {
            return const Center(
              child: Text(
                "No logs recorded yet.",
                style: TextStyle(color: Colors.grey, fontFamily: 'monospace'),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: provider.logs.length,
            separatorBuilder: (context, index) =>
                Divider(color: Theme.of(context).dividerColor, height: 1),
            itemBuilder: (context, index) {
              final log = provider.logs[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "[${log.formattedTime}]",
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.5),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        log.message,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          color: _getColorForSeverity(context, log.severity),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Color _getColorForSeverity(BuildContext context, LogSeverity severity) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    switch (severity) {
      case LogSeverity.error:
        return Theme.of(context).colorScheme.error;
      case LogSeverity.warning:
        return isDark ? Colors.orangeAccent : Colors.orange[800]!;
      case LogSeverity.bleComms:
        return isDark ? Colors.lightBlueAccent : Colors.blue[700]!;
      default:
        return isDark ? Colors.greenAccent : Colors.green[700]!;
    }
  }
}
