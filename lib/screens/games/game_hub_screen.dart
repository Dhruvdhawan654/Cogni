import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';
import 'pattern_game_screen.dart';
import 'card_match_game_screen.dart';
import 'sequence_game_screen.dart';
import 'word_game_screen.dart';

/// Hub listing all available cognitive training games.
class GameHubScreen extends StatelessWidget {
  const GameHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final padH = Responsive.horizontalPadding(context);

    final games = [
      _GameInfo(
        title: 'Pattern Recognition',
        description: 'Identify and complete visual patterns',
        icon: Icons.grid_view_rounded,
        color: AppTheme.primarySeed,
        type: 'pattern',
        builder: () => const PatternGameScreen(),
      ),
      _GameInfo(
        title: 'Card Matching',
        description: 'Find matching pairs of cards',
        icon: Icons.style_rounded,
        color: AppTheme.secondary,
        type: 'card_match',
        builder: () => const CardMatchGameScreen(),
      ),
      _GameInfo(
        title: 'Sequence Recall',
        description: 'Remember and repeat sequences',
        icon: Icons.format_list_numbered_rounded,
        color: AppTheme.tertiary,
        type: 'sequence',
        builder: () => const SequenceGameScreen(),
      ),
      _GameInfo(
        title: 'Word Recall',
        description: 'Remember and associate words',
        icon: Icons.text_fields_rounded,
        color: const Color(0xFFCF7E7E),
        type: 'word',
        builder: () => const WordGameScreen(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Brain Games')),
      body: SafeArea(
        child: ResponsiveCenter(
          child: ListView.builder(
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: 16),
            itemCount: games.length,
            itemBuilder: (context, index) {
              final game = games[index];
              final recommended = state.recommendedDifficulty(game.type);
              final played = state.totalGamesForType(game.type);
              return _GameCard(
                game: game,
                recommendedLevel: recommended,
                gamesPlayed: played,
                onTap: () {
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => game.builder()));
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GameInfo {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String type;
  final Widget Function() builder;
  _GameInfo({required this.title, required this.description, required this.icon,
      required this.color, required this.type, required this.builder});
}

class _GameCard extends StatelessWidget {
  final _GameInfo game;
  final int recommendedLevel;
  final int gamesPlayed;
  final VoidCallback onTap;
  const _GameCard({required this.game, required this.recommendedLevel,
      required this.gamesPlayed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final diffLabel = ['Easy', 'Medium', 'Hard'][recommendedLevel - 1];
    final diffColor = [AppTheme.easy, AppTheme.medium, AppTheme.hard][recommendedLevel - 1];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 60, height: 60,
                decoration: BoxDecoration(
                  color: game.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(game.icon, size: 32, color: game.color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(game.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(game.description, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    Row(children: [
                      _Chip(label: 'AI: $diffLabel', color: diffColor),
                      const SizedBox(width: 8),
                      _Chip(label: '$gamesPlayed played', color: AppTheme.textSecondary),
                    ]),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppTheme.textSecondary, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
    );
  }
}
