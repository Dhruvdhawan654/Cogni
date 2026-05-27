import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../login_screen.dart';


/// Dashboard / Home screen showing greeting, AI suggestion, and quick stats.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padH = Responsive.horizontalPadding(context);

    return Consumer<AppState>(
      builder: (context, state, _) {
        final profile = state.profile;
        final suggestion = state.aiSuggestion;
        final recentCount = state.recentSessions.length;
        final avgAcc = state.averageAccuracy();

        return Scaffold(
          appBar: AppBar(
            title: const Text('CogniTrain'),
            actions: [
              IconButton(
                icon: const Icon(Icons.notifications_rounded),
                tooltip: 'Reminders',
                onPressed: () => _showRemindersDialog(context),
              ),
              IconButton(onPressed: () async{
                await FirebaseAuth.instance.signOut();
                Navigator.pushReplacement(
              context,
              MaterialPageRoute(
              builder: (_) => const LoginScreen(),
              )
              );
              }, icon: const Icon(Icons.logout))
            ],
          ),
          body: SafeArea(
            child: ResponsiveCenter(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: padH, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── Greeting ───
                    Text(
                      'Hello, ${profile?.name ?? 'Friend'} 👋',
                      style: theme.textTheme.displayMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(_timeGreeting(), style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 24),

                    // ─── AI Suggestion Card ───
                    _SuggestionCard(suggestion: suggestion),
                    const SizedBox(height: 24),

                    // ─── Quick Stats ───
                    Text('Your Week', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 12),
                    Builder(builder: (ctx) {
                      return Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              icon: Icons.videogame_asset_rounded,
                              label: 'Games',
                              value: '$recentCount',
                              color: AppTheme.primarySeed,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.track_changes_rounded,
                              label: 'Accuracy',
                              value: '${avgAcc.toStringAsFixed(0)}%',
                              color: AppTheme.secondary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.local_fire_department_rounded,
                              label: 'Streak',
                              value: '${profile?.currentStreak ?? 0}',
                              color: AppTheme.tertiary,
                            ),
                          ),
                        ],
                      );
                    }),
                    const SizedBox(height: 24),

                    // ─── Quick Play Buttons ───
                    Text('Quick Play', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 12),
                    _QuickPlayGrid(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning! Ready to train your brain?';
    if (hour < 17) return 'Good afternoon! Time for some brain exercise!';
    return 'Good evening! Let\'s keep your mind sharp!';
  }

  void _showRemindersDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Daily Reminders'),
        content: const Text(
          'Set a daily reminder to train your brain!\n\n'
          '🔔 Reminders help build a healthy habit.\n\n'
          'Tip: Try to train at the same time every day for best results.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it!'),
          ),
        ],
      ),
    );
  }
}

// ─── Suggestion Card ───
class _SuggestionCard extends StatelessWidget {
  final String suggestion;
  const _SuggestionCard({required this.suggestion});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primarySeed.withValues(alpha: 0.15),
            AppTheme.secondary.withValues(alpha: 0.10),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.primarySeed.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome_rounded, size: 32, color: AppTheme.primarySeed),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI Suggestion',
                    style: theme.textTheme.titleMedium?.copyWith(color: AppTheme.primarySeed)),
                const SizedBox(height: 4),
                Text(suggestion, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Stat Card ───
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _StatCard({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

// ─── Quick Play Grid ───
class _QuickPlayGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cols = Responsive.gameGridColumns(context);
    final games = [
      _GameTile('Pattern\nRecognition', Icons.grid_view_rounded, AppTheme.primarySeed, '/game/pattern'),
      _GameTile('Card\nMatching', Icons.style_rounded, AppTheme.secondary, '/game/card_match'),
      _GameTile('Sequence\nRecall', Icons.format_list_numbered_rounded, AppTheme.tertiary, '/game/sequence'),
      _GameTile('Word\nRecall', Icons.text_fields_rounded, AppTheme.error, '/game/word'),
    ];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: cols,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: Responsive.isMobile(context) ? 1.3 : 1.5,
      children: games.map((g) {
        return InkWell(
          onTap: () => Navigator.pushNamed(context, g.route),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: g.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: g.color.withValues(alpha: 0.25)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(g.icon, size: 36, color: g.color),
                const SizedBox(height: 8),
                Text(g.title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600, fontSize: 15)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _GameTile {
  final String title;
  final IconData icon;
  final Color color;
  final String route;
  _GameTile(this.title, this.icon, this.color, this.route);
}
