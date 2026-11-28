import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:item_rdc_admin/theme_manager.dart';
import 'package:item_rdc_admin/widgets/app_ui.dart';

/// Modifier l'abonnement Premium d'un utilisateur directement depuis « Users info ».
Future<void> showSubscriptionSheet(
  BuildContext context, {
  required String uid,
  required String name,
  required dynamic current,
}) async {
  final fmt = DateFormat('dd-MM-yyyy HH:mm');
  final now = DateTime.now();
  DateTime? existing;
  if (current is Timestamp) existing = current.toDate();
  DateTime? expiry = (existing != null && existing.isAfter(now)) ? existing : null;
  bool saving = false;
  final messenger = ScaffoldMessenger.of(context);

  await showAppSheet(
    context,
    title: "Subscription",
    subtitle: name,
    icon: Icons.workspace_premium_rounded,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final accent = AppColors.accent(ctx);
        final theme = Theme.of(ctx);

        Future<void> pickDate() async {
          final base = expiry ?? DateTime.now();
          final d = await showDatePicker(
            context: ctx,
            initialDate: base.isBefore(DateTime.now()) ? DateTime.now() : base,
            firstDate: DateTime.now().subtract(const Duration(days: 1)),
            lastDate: DateTime.now().add(const Duration(days: 3650)),
          );
          if (d == null) return;
          final keepTime = expiry != null;
          setS(() => expiry = DateTime(
                d.year,
                d.month,
                d.day,
                keepTime ? base.hour : 23,
                keepTime ? base.minute : 59,
              ));
        }

        Future<void> pickTime() async {
          final base = expiry ?? DateTime.now();
          final t = await showTimePicker(
            context: ctx,
            initialTime: TimeOfDay.fromDateTime(base),
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
          );
          if (t == null) return;
          setS(() => expiry = DateTime(base.year, base.month, base.day, t.hour, t.minute));
        }

        Future<void> write(DateTime value, String done) async {
          setS(() => saving = true);
          try {
            await FirebaseFirestore.instance.collection('users').doc(uid).update({
              'premiumBoughtTime': FieldValue.serverTimestamp(),
              'premiumExpiryTime': Timestamp.fromDate(value),
            });
            if (ctx.mounted) Navigator.pop(ctx);
            messenger.showSnackBar(SnackBar(content: Text(done)));
          } catch (e) {
            setS(() => saving = false);
            messenger.showSnackBar(SnackBar(content: Text("Error: $e")));
          }
        }

        final active = existing != null && existing.isAfter(DateTime.now());
        Widget quick(String label, Duration d) => ActionChip(
          label: Text(label),
          onPressed: () => setS(() => expiry = DateTime.now().add(d)),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (active ? const Color(0xFF2E9E5B) : theme.colorScheme.error)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                existing == null
                    ? "Free account (no subscription yet)"
                    : active
                        ? "Premium until ${fmt.format(existing)}"
                        : "Premium expired on ${fmt.format(existing)}",
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: pickDate,
                    icon: const Icon(Icons.event_rounded, size: 18),
                    label: Text(expiry == null ? "Date" : DateFormat('dd-MM-yyyy').format(expiry!)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: pickTime,
                    icon: const Icon(Icons.schedule_rounded, size: 18),
                    label: Text(expiry == null ? "Time" : DateFormat('HH:mm').format(expiry!)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                quick("+1 hour", const Duration(hours: 1)),
                quick("+24 hours", const Duration(hours: 24)),
                quick("+7 days", const Duration(days: 7)),
                quick("+1 month", const Duration(days: 30)),
                quick("+1 year", const Duration(days: 365)),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: saving || expiry == null
                  ? null
                  : () => write(expiry!, "Premium updated until ${fmt.format(expiry!)}"),
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(expiry == null ? "Choose an expiry" : "Save · ${fmt.format(expiry!)}"),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            if (active)
              TextButton.icon(
                onPressed: saving
                    ? null
                    : () => write(
                          DateTime.now().subtract(const Duration(minutes: 1)),
                          "Premium removed",
                        ),
                icon: Icon(Icons.block_rounded, color: theme.colorScheme.error),
                label: Text("Remove premium", style: TextStyle(color: theme.colorScheme.error)),
              ),
          ],
        );
      },
    ),
  );
}
