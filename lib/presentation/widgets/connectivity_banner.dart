import 'package:cliccot_task/data/datasources/attendance_remote_datasource.dart';
import 'package:flutter/material.dart';

class ConnectivityBanner extends StatelessWidget {
  const ConnectivityBanner({
    super.key,
    required this.isOnline,
    required this.isSyncing,
    required this.isSimulatedOffline,
    required this.failureMode,
    required this.onToggleSimulatedOffline,
    required this.onFailureModeChanged,
  });

  final bool isOnline;
  final bool isSyncing;
  final bool isSimulatedOffline;
  final SimulatedFailureMode failureMode;
  final ValueChanged<bool> onToggleSimulatedOffline;
  final ValueChanged<SimulatedFailureMode> onFailureModeChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color bgColor;
    final Color fgColor;
    final IconData icon;
    final String statusText;

    if (isSyncing) {
      bgColor = colorScheme.primaryContainer;
      fgColor = colorScheme.onPrimaryContainer;
      icon = Icons.sync;
      statusText = 'Syncing pending records to server...';
    } else if (isOnline) {
      bgColor = Colors.green.shade50;
      fgColor = Colors.green.shade900;
      icon = Icons.cloud_done_outlined;
      statusText = 'Online • Auto-sync active';
    } else {
      bgColor = Colors.orange.shade50;
      fgColor = Colors.orange.shade900;
      icon = Icons.cloud_off_outlined;
      statusText = isSimulatedOffline
          ? 'Offline (Simulated) • Saving locally to Hive'
          : 'No Internet • Saving locally to Hive';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(color: fgColor.withValues(alpha: 0.18)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isSyncing)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fgColor,
                  ),
                )
              else
                Icon(icon, size: 18, color: fgColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: fgColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Offline Mode',
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Switch.adaptive(
                    value: isSimulatedOffline,
                    onChanged: onToggleSimulatedOffline,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.dns_outlined,
                size: 15,
                color: fgColor.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 6),
              Text(
                'API Simulator:',
                style: TextStyle(
                  fontSize: 12,
                  color: fgColor.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<SimulatedFailureMode>(
                    value: failureMode,
                    isDense: true,
                    style: TextStyle(
                      fontSize: 12,
                      color: fgColor,
                      fontWeight: FontWeight.w600,
                    ),
                    items: SimulatedFailureMode.values
                        .map(
                          (mode) => DropdownMenuItem<SimulatedFailureMode>(
                            value: mode,
                            child: Text(mode.label),
                          ),
                        )
                        .toList(),
                    onChanged: (mode) {
                      if (mode != null) onFailureModeChanged(mode);
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
