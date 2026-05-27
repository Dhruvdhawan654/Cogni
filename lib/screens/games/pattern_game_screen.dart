import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/app_state.dart';
import '../../models/game_session.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';

/// Pattern Recognition Game
class PatternGameScreen extends StatefulWidget {
  const PatternGameScreen({super.key});

  @override
  State<PatternGameScreen> createState() => _PatternGameScreenState();
}

class _PatternGameScreenState extends State<PatternGameScreen> {
  final _rng = Random();
  late int _difficulty;
  int _round = 0;
  int _totalRounds = 5;
  int _correct = 0;
  int _wrong = 0;
  bool _answered = false;
  bool _gameOver = false;
  late Stopwatch _sw;

  late int _gridSize;
  late List<Color> _pattern;
  late int _hiddenIndex;
  late Color _hiddenColor;
  late List<Color> _options;

  final _patternColors = [
    const Color(0xFF5B7FD4), const Color(0xFF7EC8A9),
    const Color(0xFFF2C97D), const Color(0xFFD35D5D),
    const Color(0xFFB39DDB), const Color(0xFF80CBC4),
    const Color(0xFFFFAB91), const Color(0xFFA5D6A7),
  ];

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _difficulty = state.recommendedDifficulty('pattern');
    _gridSize = _difficulty + 2;
    _totalRounds = 3 + _difficulty * 2;
    _sw = Stopwatch()..start();
    _generateRound();
  }

  void _generateRound() {
    final totalCells = _gridSize * _gridSize;
    final numColors = min(_difficulty + 2, _patternColors.length);
    _pattern = List.generate(totalCells, (i) => _patternColors[i % numColors]);
    _hiddenIndex = _rng.nextInt(totalCells);
    _hiddenColor = _pattern[_hiddenIndex];
    final opts = <Color>{_hiddenColor};
    while (opts.length < min(4, numColors)) {
      opts.add(_patternColors[_rng.nextInt(numColors)]);
    }
    _options = opts.toList()..shuffle(_rng);
    _answered = false;
  }

  void _onSelect(Color color) {
    if (_answered || _gameOver) return;
    setState(() {
      _answered = true;
      if (color == _hiddenColor) _correct++; else _wrong++;
    });
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      if (_round + 1 >= _totalRounds) { _endGame(); } else {
        setState(() { _round++; _generateRound(); });
      }
    });
  }

  void _endGame() {
    _sw.stop();
    setState(() => _gameOver = true);
    context.read<AppState>().recordSession(GameSession(
      id: const Uuid().v4(), gameType: 'pattern', difficultyLevel: _difficulty,
      score: (_correct * 100 ~/ _totalRounds), totalPossible: _totalRounds,
      durationSeconds: _sw.elapsed.inSeconds, correctAnswers: _correct,
      wrongAnswers: _wrong, playedAt: DateTime.now(),
    ));
  }

  void _restart() {
    setState(() {
      _round = 0; _correct = 0; _wrong = 0; _gameOver = false;
      _sw = Stopwatch()..start(); _generateRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_gameOver) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pattern Recognition')),
        body: ResponsiveCenter(child: _ResultView(
          correct: _correct, total: _totalRounds,
          seconds: _sw.elapsed.inSeconds,
          onRestart: _restart, onExit: () => Navigator.pop(context),
        )),
      );
    }

    final maxGridSize = Responsive.isMobile(context) ? 300.0 : 400.0;
    final optionSize = Responsive.isMobile(context) ? 56.0 : 72.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Pattern Recognition')),
      body: SafeArea(
        child: ResponsiveCenter(
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: Responsive.horizontalPadding(context), vertical: 16),
            child: Column(
              children: [
                _ProgressBar(current: _round + 1, total: _totalRounds),
                const SizedBox(height: 16),
                Text('Find the missing color!', style: theme.textTheme.titleLarge),
                const SizedBox(height: 20),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxGridSize, maxHeight: maxGridSize),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: _gridSize, mainAxisSpacing: 6, crossAxisSpacing: 6),
                          itemCount: _gridSize * _gridSize,
                          itemBuilder: (ctx, i) {
                            final isHidden = i == _hiddenIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              decoration: BoxDecoration(
                                color: isHidden && !_answered ? Colors.grey.shade300 : _pattern[i],
                                borderRadius: BorderRadius.circular(12),
                                border: isHidden && !_answered
                                    ? Border.all(color: AppTheme.primarySeed, width: 3) : null,
                              ),
                              child: isHidden && !_answered
                                  ? const Center(child: Icon(Icons.help_outline_rounded, color: Colors.white54, size: 28))
                                  : null,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Tap the correct color:', style: theme.textTheme.bodyLarge),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  children: _options.map((c) {
                    final isCorrect = c == _hiddenColor;
                    return GestureDetector(
                      onTap: () => _onSelect(c),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: optionSize, height: optionSize,
                        decoration: BoxDecoration(
                          color: c, borderRadius: BorderRadius.circular(16),
                          border: _answered && isCorrect ? Border.all(color: Colors.green, width: 4) : null,
                          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 3))],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final int current, total;
  const _ProgressBar({required this.current, required this.total});
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Round $current / $total', style: Theme.of(context).textTheme.bodyMedium),
      ]),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(value: current / total, minHeight: 8,
          backgroundColor: Colors.grey.shade200,
          valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primarySeed)),
      ),
    ]);
  }
}

class _ResultView extends StatelessWidget {
  final int correct, total, seconds;
  final VoidCallback onRestart, onExit;
  const _ResultView({required this.correct, required this.total, required this.seconds,
      required this.onRestart, required this.onExit});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = (correct / total * 100).round();
    final emoji = pct >= 80 ? '🌟' : pct >= 50 ? '👍' : '💪';
    return Center(child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(emoji, style: const TextStyle(fontSize: 64)),
        const SizedBox(height: 16),
        Text('$pct% Accuracy', style: theme.textTheme.displayMedium?.copyWith(
          color: pct >= 80 ? AppTheme.secondary : pct >= 50 ? AppTheme.tertiary : AppTheme.error)),
        const SizedBox(height: 8),
        Text('$correct of $total correct • ${seconds}s', style: theme.textTheme.bodyLarge),
        const SizedBox(height: 32),
        SizedBox(width: 240, child: ElevatedButton(onPressed: onRestart, child: const Text('Play Again'))),
        const SizedBox(height: 12),
        TextButton(onPressed: onExit, child: const Text('Back to Games')),
      ]),
    ));
  }
}
