import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../providers/app_state.dart';
import '../../models/game_session.dart';
import '../../core/theme.dart';
import '../../core/responsive.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padH = Responsive.horizontalPadding(context);
    return Consumer<AppState>(
      builder: (context, state, _) {
        final sessions = state.sessions;
        return Scaffold(
          appBar: AppBar(title: const Text('Progress')),
          body: sessions.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.bar_chart_rounded, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text('No data yet', style: theme.textTheme.titleLarge?.copyWith(color: Colors.grey)),
                  const SizedBox(height: 8),
                  Text('Play some games to see your progress!', style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
                ]))
              : ResponsiveCenter(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: 20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Overall', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                      _buildOverallRow(state, theme),
                      const SizedBox(height: 28),
                      Text('Accuracy Trend', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                      SizedBox(height: 220, child: _buildChart(sessions)),
                      const SizedBox(height: 28),
                      Text('Game Breakdown', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                      ..._buildGameCards(state),
                      const SizedBox(height: 28),
                      if (state.weakAreas.isNotEmpty) ...[
                        Text('Focus Areas', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 12),
                        ...state.weakAreas.take(2).map((g) {
                          final avg = state.averageAccuracy(gameType: g);
                          return ListTile(
                            leading: Icon(Icons.warning_amber_rounded,
                                color: avg < 50 ? AppTheme.error : AppTheme.tertiary),
                            title: Text(_gameLabel(g)),
                            subtitle: Text('Avg accuracy: ${avg.toStringAsFixed(0)}%'),
                          );
                        }),
                      ],
                    ]),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildOverallRow(AppState state, ThemeData theme) {
    Widget tile(String label, String value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Text(value, style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13)),
        ]),
      ),
    );
    return Row(children: [
      tile('Games', '${state.sessions.length}', AppTheme.primarySeed),
      const SizedBox(width: 12),
      tile('Avg Acc', '${state.averageAccuracy().toStringAsFixed(0)}%', AppTheme.secondary),
      const SizedBox(width: 12),
      tile('Streak', '${state.profile?.currentStreak ?? 0}', AppTheme.tertiary),
    ]);
  }

  Widget _buildChart(List<GameSession> sessions) {
    final data = sessions.length > 20 ? sessions.sublist(sessions.length - 20) : sessions;
    final spots = List.generate(data.length, (i) => FlSpot(i.toDouble(), data[i].accuracy));
    return LineChart(LineChartData(
      minY: 0, maxY: 100,
      gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 25,
        getDrawingHorizontalLine: (_) => FlLine(color: Colors.grey.shade200, strokeWidth: 1)),
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 36, interval: 25,
          getTitlesWidget: (v, _) => Text('${v.toInt()}%', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)))),
        bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      borderData: FlBorderData(show: false),
      lineBarsData: [LineChartBarData(
        spots: spots, isCurved: true, color: AppTheme.primarySeed, barWidth: 3,
        dotData: FlDotData(show: true, getDotPainter: (_, __, ___, ____) =>
          FlDotCirclePainter(radius: 3, color: AppTheme.primarySeed, strokeWidth: 0)),
        belowBarData: BarAreaData(show: true, color: AppTheme.primarySeed.withValues(alpha: 0.08)),
      )],
    ));
  }

  List<Widget> _buildGameCards(AppState state) {
    const types = ['pattern', 'card_match', 'sequence', 'word'];
    const labels = ['Pattern Recognition', 'Card Matching', 'Sequence Recall', 'Word Recall'];
    const icons = [Icons.grid_view_rounded, Icons.style_rounded, Icons.format_list_numbered_rounded, Icons.text_fields_rounded];
    const colors = [AppTheme.primarySeed, AppTheme.secondary, AppTheme.tertiary, Color(0xFFCF7E7E)];
    return List.generate(types.length, (i) {
      final count = state.totalGamesForType(types[i]);
      final avg = state.averageAccuracy(gameType: types[i]);
      return Card(child: ListTile(
        leading: Container(width: 44, height: 44,
          decoration: BoxDecoration(color: colors[i].withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
          child: Icon(icons[i], color: colors[i])),
        title: Text(labels[i]),
        subtitle: Text('$count games • ${avg.toStringAsFixed(0)}% avg'),
        trailing: SizedBox(width: 48, height: 8, child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: (avg / 100).clamp(0.0, 1.0),
            backgroundColor: Colors.grey.shade200, valueColor: AlwaysStoppedAnimation(colors[i])))),
      ));
    });
  }

  String _gameLabel(String type) {
    const map = {'pattern': 'Pattern Recognition', 'card_match': 'Card Matching', 'sequence': 'Sequence Recall', 'word': 'Word Recall'};
    return map[type] ?? type;
  }
}
