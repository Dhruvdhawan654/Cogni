import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';

/// Personal Vault – user dashboard with stats, notes, and profile.
class VaultScreen extends StatelessWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padH = Responsive.horizontalPadding(context);
    return Consumer<AppState>(
      builder: (context, state, _) {
        final profile = state.profile;
        return Scaffold(
          appBar: AppBar(title: const Text('Personal Vault')),
          body: SafeArea(
            child: ResponsiveCenter(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: padH, vertical: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Profile card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        AppTheme.primarySeed.withValues(alpha: 0.12),
                        AppTheme.secondary.withValues(alpha: 0.08),
                      ]),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 32, backgroundColor: AppTheme.primarySeed,
                        child: Text((profile?.name ?? '?')[0].toUpperCase(),
                          style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(profile?.name ?? 'User', style: theme.textTheme.titleLarge),
                        if (profile != null && profile.age > 0)
                          Text('Age: ${profile.age}', style: theme.textTheme.bodyMedium),
                        Text('Games played: ${profile?.totalGamesPlayed ?? 0}', style: theme.textTheme.bodyMedium),
                      ])),
                    ]),
                  ),
                  const SizedBox(height: 28),

                  // Personal Notes
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('Personal Notes', style: theme.textTheme.titleLarge),
                    IconButton(
                      icon: const Icon(Icons.add_circle_rounded, size: 28),
                      color: AppTheme.primarySeed,
                      onPressed: () => _addNote(context),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (state.notes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text('No notes yet. Tap + to add a reminder or thought.', style: theme.textTheme.bodyMedium),
                    )
                  else
                    ...state.notes.asMap().entries.map((e) => Card(child: ListTile(
                      leading: const Icon(Icons.note_rounded, color: AppTheme.tertiary),
                      title: Text(e.value, style: theme.textTheme.bodyLarge),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.error),
                        onPressed: () => state.removeNote(e.key),
                      ),
                    ))),
                  const SizedBox(height: 28),

                  // Motivation
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.secondary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(children: [
                      const Text('💡', style: TextStyle(fontSize: 32)),
                      const SizedBox(height: 8),
                      Text('Every day of training makes a difference!',
                          style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                      const SizedBox(height: 4),
                      Text('Keep up the great work.',
                          style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  void _addNote(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('New Note'),
        content: TextField(controller: ctrl, autofocus: true, maxLines: 3,
          decoration: const InputDecoration(hintText: 'Write something...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) context.read<AppState>().addNote(ctrl.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
