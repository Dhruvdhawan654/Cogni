import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../providers/app_state.dart';
import '../../models/game_session.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';

/// Sequence Recall Game
class SequenceGameScreen extends StatefulWidget {
  const SequenceGameScreen({super.key});
  @override
  State<SequenceGameScreen> createState() => _SequenceGameScreenState();
}

class _SequenceGameScreenState extends State<SequenceGameScreen> {
  final _rng = Random();
  late int _difficulty, _currentLength, _totalRounds, _buttonCount;
  int _round = 0, _correct = 0, _wrong = 0;
  bool _gameOver = false, _showingSequence = false, _waitingInput = false;
  late Stopwatch _sw;
  List<int> _sequence = [];
  List<int> _userInput = [];
  int _highlightedIndex = -1;

  static const _colors = [
    Color(0xFF5B7FD4), Color(0xFF7EC8A9), Color(0xFFF2C97D),
    Color(0xFFD35D5D), Color(0xFFB39DDB), Color(0xFF80CBC4),
  ];

  @override
  void initState() {
    super.initState();
    _difficulty = context.read<AppState>().recommendedDifficulty('sequence');
    _buttonCount = 4 + (_difficulty - 1);
    _currentLength = 2 + _difficulty;
    _totalRounds = 3 + _difficulty;
    _sw = Stopwatch()..start();
    _startRound();
  }

  void _startRound() {
    _sequence = List.generate(_currentLength, (_) => _rng.nextInt(_buttonCount));
    _userInput = [];
    _showSequence();
  }

  Future<void> _showSequence() async {
    setState(() => _showingSequence = true);
    await Future.delayed(const Duration(milliseconds: 500));
    for (int i = 0; i < _sequence.length; i++) {
      if (!mounted) return;
      setState(() => _highlightedIndex = _sequence[i]);
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      setState(() => _highlightedIndex = -1);
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (!mounted) return;
    setState(() { _showingSequence = false; _waitingInput = true; });
  }

  void _onButtonTap(int index) {
    if (!_waitingInput || _gameOver) return;
    setState(() { _userInput.add(index); _highlightedIndex = index; });
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _highlightedIndex = -1);
    });
    final pos = _userInput.length - 1;
    if (_userInput[pos] != _sequence[pos]) { _wrong++; _nextRound(); return; }
    if (_userInput.length == _sequence.length) { _correct++; _currentLength++; _nextRound(); }
  }

  void _nextRound() {
    _waitingInput = false;
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      if (_round + 1 >= _totalRounds) { _endGame(); } else {
        setState(() { _round++; _startRound(); });
      }
    });
  }

  void _endGame() {
    _sw.stop();
    setState(() => _gameOver = true);
    context.read<AppState>().recordSession(GameSession(
      id: const Uuid().v4(), gameType: 'sequence', difficultyLevel: _difficulty,
      score: (_correct * 100 ~/ _totalRounds), totalPossible: _totalRounds,
      durationSeconds: _sw.elapsed.inSeconds, correctAnswers: _correct,
      wrongAnswers: _wrong, playedAt: DateTime.now(),
    ));
  }

  void _restart() {
    setState(() {
      _difficulty = context.read<AppState>().recommendedDifficulty('sequence');
      _buttonCount = 4 + (_difficulty - 1);
      _currentLength = 2 + _difficulty;
      _totalRounds = 3 + _difficulty;
      _round = 0; _correct = 0; _wrong = 0; _gameOver = false;
      _sw = Stopwatch()..start(); _startRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final btnSize = Responsive.isMobile(context) ? 72.0 : 90.0;

    if (_gameOver) {
      final pct = (_correct * 100 / _totalRounds).round();
      return Scaffold(
        appBar: AppBar(title: const Text('Sequence Recall')),
        body: ResponsiveCenter(child: Center(child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(pct >= 80 ? '🌟' : pct >= 50 ? '👍' : '💪', style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text('$pct% Accuracy', style: theme.textTheme.displayMedium?.copyWith(
              color: pct >= 80 ? AppTheme.secondary : pct >= 50 ? AppTheme.tertiary : AppTheme.error)),
            const SizedBox(height: 8),
            Text('$_correct of $_totalRounds correct • ${_sw.elapsed.inSeconds}s', style: theme.textTheme.bodyLarge),
            const SizedBox(height: 32),
            SizedBox(width: 240, child: ElevatedButton(onPressed: _restart, child: const Text('Play Again'))),
            const SizedBox(height: 12),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back to Games')),
          ]),
        ))),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Sequence Recall')),
      body: SafeArea(
        child: ResponsiveCenter(
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: Responsive.horizontalPadding(context), vertical: 16),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Round ${_round + 1} / $_totalRounds', style: theme.textTheme.bodyLarge),
                Text('Length: $_currentLength', style: theme.textTheme.bodyLarge),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_round + 1) / _totalRounds, minHeight: 8,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation(AppTheme.primarySeed)),
              ),
              const SizedBox(height: 24),
              Text(_showingSequence ? 'Watch the sequence...'
                  : _waitingInput ? 'Now repeat it!' : 'Get ready...',
                  style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (_waitingInput) Text('${_userInput.length} / ${_sequence.length}', style: theme.textTheme.bodyMedium),
              const Spacer(),
              Wrap(
                spacing: 16, runSpacing: 16, alignment: WrapAlignment.center,
                children: List.generate(_buttonCount, (i) {
                  final isH = _highlightedIndex == i;
                  final color = _colors[i % _colors.length];
                  return GestureDetector(
                    onTap: () => _onButtonTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: btnSize, height: btnSize,
                      decoration: BoxDecoration(
                        color: isH ? color : color.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: color, width: 3),
                        boxShadow: isH ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 16, spreadRadius: 2)] : [],
                      ),
                    ),
                  );
                }),
              ),
              const Spacer(),
            ]),
          ),
        ),
      ),
    );
  }
}
