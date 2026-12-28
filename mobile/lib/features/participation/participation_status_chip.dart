import 'package:flutter/material.dart';

import 'participation_models.dart';

class ParticipationStatusChip extends StatelessWidget {
  const ParticipationStatusChip({super.key, required this.status});

  final ParticipationStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (status) {
      ParticipationStatus.pending => (Icons.hourglass_empty, scheme.onSurface),
      ParticipationStatus.approved => (
        Icons.check_circle,
        Theme.of(context).brightness == Brightness.dark
            ? Colors.green.shade300
            : Colors.green.shade800,
      ),
      ParticipationStatus.rejected => (Icons.cancel, scheme.error),
      ParticipationStatus.cancelled => (Icons.undo, scheme.onSurfaceVariant),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Text(
          status.label,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
