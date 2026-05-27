import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/app_state.dart';
import '../../models/game_session.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';

/// Memory Card Matching Game
class CardMatchGameScreen extends StatefulWidget {
  const CardMatchGameScreen({super.key});
  @override
  State<CardMatchGameScreen> createState() => _CardMatchGameScreenState();
}

class _CardMatchGameScreenState extends State<CardMatchGameScreen> {
  final _rng = Random();
  late int _difficulty, _pairCount;
  late List<_CardData> _cards;
  int? _firstIndex, _secondIndex;
  bool _processing = false;
  int _matchesFound = 0, _attempts = 0;
  bool _gameOver = false;
  late Stopwatch _sw;

  static const _emojis = [
    '🌸','🌻','🍎','🍊','🐶','🐱','🎵','⭐',
    '🌙','🦋','🌈','🍀','🎈','🏠','☀️','🌺',
  ];

  @override
  void initState() {
    super.initState();
    _difficulty = context.read<AppState>().recommendedDifficulty('card_match');
    _pairCount = 3 + _difficulty * 2;
    _sw = Stopwatch()..start();
    _setupCards();
  }

  void _setupCards() {
    final chosen = (_emojis.toList()..shuffle(_rng)).take(_pairCount).toList();
    final all = [...chosen, ...chosen]..shuffle(_rng);
    _cards = all.map((e) => _CardData(emoji: e)).toList();
  }

  void _onCardTap(int index) {
    if (_processing || _gameOver || _cards[index].faceUp || _cards[index].matched) return;
    setState(() {
      _cards[index].faceUp = true;
      if (_firstIndex == null) { _firstIndex = index; }
      else { _secondIndex = index; _attempts++; _processing = true; _checkMatch(); }
    });
  }

  void _checkMatch() {
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() {
        if (_cards[_firstIndex!].emoji == _cards[_secondIndex!].emoji) {
          _cards[_firstIndex!].matched = true;
          _cards[_secondIndex!].matched = true;
          _matchesFound++;
          if (_matchesFound == _pairCount) _endGame();
        } else {
          _cards[_firstIndex!].faceUp = false;
          _cards[_secondIndex!].faceUp = false;
        }
        _firstIndex = null; _secondIndex = null; _processing = false;
      });
    });
  }

  void _endGame() {
    _sw.stop(); _gameOver = true;
    context.read<AppState>().recordSession(GameSession(
      id: const Uuid().v4(), gameType: 'card_match', difficultyLevel: _difficulty,
      score: (_pairCount * 100 ~/ max(_attempts, 1)).clamp(0, 100),
      totalPossible: _pairCount, durationSeconds: _sw.elapsed.inSeconds,
      correctAnswers: _matchesFound, wrongAnswers: _attempts - _matchesFound,
      playedAt: DateTime.now(),
    ));
  }

  void _restart() {
    setState(() {
      _firstIndex = null; _secondIndex = null; _processing = false;
      _matchesFound = 0; _attempts = 0; _gameOver = false;
      _sw = Stopwatch()..start(); _setupCards();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_gameOver) {
      final pct = (_pairCount * 100 / max(_attempts, 1)).round().clamp(0, 100);
      return Scaffold(
        appBar: AppBar(title: const Text('Card Matching')),
        body: ResponsiveCenter(child: Center(child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(pct >= 70 ? '🌟' : '👍', style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text('All Matched!', style: theme.textTheme.displayMedium?.copyWith(color: AppTheme.secondary)),
            const SizedBox(height: 8),
            Text('$_matchesFound pairs in $_attempts attempts • ${_sw.elapsed.inSeconds}s', style: theme.textTheme.bodyLarge),
            const SizedBox(height: 32),
            SizedBox(width: 240, child: ElevatedButton(onPressed: _restart, child: const Text('Play Again'))),
            const SizedBox(height: 12),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back to Games')),
          ]),
        ))),
      );
    }

    final crossCount = Responsive.cardMatchColumns(context, _cards.length);
    return Scaffold(
      appBar: AppBar(title: const Text('Card Matching')),
      body: SafeArea(
        child: ResponsiveCenter(
          child: Column(children: [
            Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: Responsive.horizontalPadding(context), vertical: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Pairs: $_matchesFound / $_pairCount', style: theme.textTheme.bodyLarge),
                Text('Attempts: $_attempts', style: theme.textTheme.bodyLarge),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: Responsive.isMobile(context) ? 400 : 600),
                    child: GridView.builder(
                      shrinkWrap: true,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossCount, mainAxisSpacing: 10, crossAxisSpacing: 10),
                      itemCount: _cards.length,
                      itemBuilder: (ctx, i) {
                        final card = _cards[i];
                        return GestureDetector(
                          onTap: () => _onCardTap(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            decoration: BoxDecoration(
                              color: card.matched
                                  ? AppTheme.secondary.withValues(alpha: 0.2)
                                  : card.faceUp ? Colors.white : AppTheme.primarySeed,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: card.faceUp || card.matched ? [] : [
                                BoxShadow(color: AppTheme.primarySeed.withValues(alpha: 0.3),
                                    blurRadius: 6, offset: const Offset(0, 3)),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                card.faceUp || card.matched ? card.emoji : '?',
                                style: TextStyle(fontSize: card.faceUp || card.matched ? 32 : 28,
                                    color: card.faceUp || card.matched ? null : Colors.white70),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _CardData {
  final String emoji;
  bool faceUp, matched;
  _CardData({required this.emoji, this.faceUp = false, this.matched = false});
}
