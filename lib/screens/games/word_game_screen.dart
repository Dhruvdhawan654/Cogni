import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/app_state.dart';
import '../../models/game_session.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';

/// Word Recall & Association Game
class WordGameScreen extends StatefulWidget {
  const WordGameScreen({super.key});
  @override
  State<WordGameScreen> createState() => _WordGameScreenState();
}

class _WordGameScreenState extends State<WordGameScreen> {
  final _rng = Random();
  late int _difficulty, _wordCount, _totalRounds;
  int _round = 0, _correct = 0, _wrong = 0;
  bool _gameOver = false, _studyPhase = true;
  late Stopwatch _sw;
  List<String> _studyWords = [];
  List<String> _allOptions = [];
  final Set<String> _selected = {};

  static const _wordPool = [
    'Sun','Tree','Cat','Book','Chair','Cloud','River','Clock',
    'Flower','Bird','Rain','Door','Star','Fish','Garden','Bridge',
    'Moon','Key','Lamp','Music','Apple','House','Ocean','Leaf',
    'Snow','Fire','Cup','Stone','Wind','Bell','Cake','Hat',
  ];

  @override
  void initState() {
    super.initState();
    _difficulty = context.read<AppState>().recommendedDifficulty('word');
    _wordCount = 3 + _difficulty;
    _totalRounds = 2 + _difficulty;
    _sw = Stopwatch()..start();
    _startRound();
  }

  void _startRound() {
    final pool = _wordPool.toList()..shuffle(_rng);
    _studyWords = pool.take(_wordCount).toList();
    final distractors = pool.skip(_wordCount).take(_wordCount).toList();
    _allOptions = [..._studyWords, ...distractors]..shuffle(_rng);
    _selected.clear();
    _studyPhase = true;
  }

  void _finishStudy() => setState(() => _studyPhase = false);

  void _toggleWord(String word) {
    if (_studyPhase || _gameOver) return;
    setState(() { _selected.contains(word) ? _selected.remove(word) : _selected.add(word); });
  }

  void _submitRound() {
    _correct += _selected.where((w) => _studyWords.contains(w)).length;
    _wrong += _selected.where((w) => !_studyWords.contains(w)).length;
    if (_round + 1 >= _totalRounds) { _endGame(); } else {
      setState(() { _round++; _startRound(); });
    }
  }

  void _endGame() {
    _sw.stop();
    setState(() => _gameOver = true);
    final total = _wordCount * _totalRounds;
    context.read<AppState>().recordSession(GameSession(
      id: const Uuid().v4(), gameType: 'word', difficultyLevel: _difficulty,
      score: (_correct * 100 ~/ total).clamp(0, 100), totalPossible: total,
      durationSeconds: _sw.elapsed.inSeconds, correctAnswers: _correct,
      wrongAnswers: _wrong, playedAt: DateTime.now(),
    ));
  }

  void _restart() {
    setState(() {
      _difficulty = context.read<AppState>().recommendedDifficulty('word');
      _wordCount = 3 + _difficulty; _totalRounds = 2 + _difficulty;
      _round = 0; _correct = 0; _wrong = 0; _gameOver = false;
      _sw = Stopwatch()..start(); _startRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padH = Responsive.horizontalPadding(context);

    if (_gameOver) {
      final total = _wordCount * _totalRounds;
      final pct = (_correct * 100 / total).round().clamp(0, 100);
      return Scaffold(
        appBar: AppBar(title: const Text('Word Recall')),
        body: ResponsiveCenter(child: Center(child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(pct >= 80 ? '🌟' : pct >= 50 ? '👍' : '💪', style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text('$pct% Recall', style: theme.textTheme.displayMedium?.copyWith(
              color: pct >= 80 ? AppTheme.secondary : pct >= 50 ? AppTheme.tertiary : AppTheme.error)),
            const SizedBox(height: 8),
            Text('$_correct words recalled • ${_sw.elapsed.inSeconds}s', style: theme.textTheme.bodyLarge),
            const SizedBox(height: 32),
            SizedBox(width: 240, child: ElevatedButton(onPressed: _restart, child: const Text('Play Again'))),
            const SizedBox(height: 12),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back to Games')),
          ]),
        ))),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Word Recall')),
      body: SafeArea(
        child: ResponsiveCenter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Round ${_round + 1} / $_totalRounds', style: theme.textTheme.bodyLarge),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_round + 1) / _totalRounds, minHeight: 8,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation(AppTheme.primarySeed)),
              ),
              const SizedBox(height: 24),
              if (_studyPhase) ...[
                Text('Memorise these words:', style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                Expanded(child: Center(child: Wrap(
                  spacing: 12, runSpacing: 12, alignment: WrapAlignment.center,
                  children: _studyWords.map((w) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySeed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.primarySeed.withValues(alpha: 0.3)),
                    ),
                    child: Text(w, style: theme.textTheme.titleMedium?.copyWith(color: AppTheme.primarySeed)),
                  )).toList(),
                ))),
                SizedBox(width: 240, child: ElevatedButton(onPressed: _finishStudy, child: const Text('I\'m Ready!'))),
              ] else ...[
                Text('Select the words you saw:', style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                Expanded(child: Center(child: Wrap(
                  spacing: 10, runSpacing: 10, alignment: WrapAlignment.center,
                  children: _allOptions.map((w) {
                    final isSel = _selected.contains(w);
                    return GestureDetector(
                      onTap: () => _toggleWord(w),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: isSel ? AppTheme.secondary.withValues(alpha: 0.2) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSel ? AppTheme.secondary : Colors.grey.shade300,
                            width: isSel ? 2 : 1),
                        ),
                        child: Text(w, style: theme.textTheme.bodyLarge?.copyWith(
                          color: isSel ? AppTheme.secondary : AppTheme.textPrimary,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal)),
                      ),
                    );
                  }).toList(),
                ))),
                SizedBox(width: 240, child: ElevatedButton(
                  onPressed: _selected.isNotEmpty ? _submitRound : null,
                  child: const Text('Submit'))),
              ],
              const SizedBox(height: 16),
            ]),
          ),
        ),
      ),
    );
  }
}
