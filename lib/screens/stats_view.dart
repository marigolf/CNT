import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../models.dart';
import 'timer_view.dart' show fmtMs;

class StatsView extends StatefulWidget {
  const StatsView({super.key});
  @override
  State<StatsView> createState() => _StatsViewState();
}

class _StatsViewState extends State<StatsView> {
  Timer? _activeRankTicker;

  @override
  void initState() {
    super.initState();
    _activeRankTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final hasActiveRank =
          context.read<AppState>().ranks.any((rank) => rank.studying);
      if (hasActiveRank) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().loadStats();
    });
  }

  @override
  void dispose() {
    _activeRankTicker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final text = (String key) => AppText.text(st.languageCode, key);
    final user = st.user!;
    final dl = user.dayLog;
    int t(Subject s) => st.subjectStudyMs(s);
    final subjects = [...user.subjects]..sort((a, b) => t(b).compareTo(t(a)));
    final maxMs =
        subjects.isEmpty ? 1 : subjects.map(t).fold(1, (a, b) => a > b ? a : b);

    return RefreshIndicator(
      onRefresh: () => context.read<AppState>().loadStats(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${text('today')} · ${AppState.todayStr()}',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          if (st.statsErrorText != null) ...[
            const SizedBox(height: 8),
            Text(st.statsErrorText!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          // 요약 카드
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _stat(text('study'), fmtMs(dl?.studyMs ?? 0),
                  const Color(0xFFE8552D)),
              _stat(text('max_session'), fmtMs(dl?.maxStudyMs ?? 0),
                  Colors.blueAccent),
              _stat(text('added'), fmtMs(dl?.addedMs ?? 0), Colors.greenAccent),
              if ((dl?.restMs ?? 0) > 0)
                _stat(text('rest'), fmtMs(dl!.restMs), Colors.grey),
            ],
          ),
          const SizedBox(height: 24),
          // 과목별 막대
          Text(text('today_by_subject'),
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...subjects.map((s) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                        width: 120,
                        child: Text(s.title, overflow: TextOverflow.ellipsis)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: maxMs == 0 ? 0 : t(s) / maxMs,
                          minHeight: 14,
                          backgroundColor: Colors.white10,
                          valueColor: AlwaysStoppedAnimation(s.color),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                        width: 76,
                        child: Text(fmtMs(t(s)),
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                                color: Colors.grey,
                                fontFeatures: [FontFeature.tabularFigures()]))),
                  ],
                ),
              )),
          const SizedBox(height: 24),
          // 내 랭킹
          Text(
              '${text('category_ranking')}${user.category.isNotEmpty ? ' · ${user.category}' : ''}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(text('top_category'),
              style: TextStyle(color: Colors.grey[600], fontSize: 11)),
          const SizedBox(height: 8),
          if (st.statsLoading)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator()))
          else ...[
            Card(
              child: ListTile(
                leading:
                    const Icon(Icons.emoji_events, color: Color(0xFFE8552D)),
                title: Text(text('my_rank')),
                trailing: Text(st.myRank != null ? '#${st.myRank}' : '—',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 8),
            if (st.ranks.isNotEmpty)
              Text(text('country_ranking'),
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
            ...st.ranks.asMap().entries.map((e) => ListTile(
                  dense: true,
                  leading: CircleAvatar(
                      radius: 14,
                      child: Text('${e.key + 1}',
                          style: const TextStyle(fontSize: 12))),
                  title: Text(e.value.nickname),
                  trailing: Text(fmtMs(e.value.currentStudyMs),
                      style: const TextStyle(
                          color: Colors.grey,
                          fontFeatures: [FontFeature.tabularFigures()])),
                )),
            if (st.rankHasMore)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: st.rankLoadingMore
                      ? const CircularProgressIndicator()
                      : OutlinedButton(
                          onPressed: () =>
                              context.read<AppState>().loadMoreRanks(),
                          child: Text(text('load_more')),
                        ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[400], fontSize: 12)),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  fontFeatures: [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}
