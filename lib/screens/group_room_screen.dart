import 'package:flutter/material.dart';
import 'dart:async';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../models.dart';
import '../main.dart' show kBrand, kCard;
import 'timer_view.dart' show fmtMs;
import 'group_chat_screen.dart';

class GroupRoomScreen extends StatefulWidget {
  final Group group;
  final bool joined;
  const GroupRoomScreen({super.key, required this.group, required this.joined});
  @override
  State<GroupRoomScreen> createState() => _GroupRoomScreenState();
}

class _GroupRoomScreenState extends State<GroupRoomScreen> {
  late Future<List<GroupMember>> _future;
  Timer? _liveTicker;

  @override
  void initState() {
    super.initState();
    _future = context.read<AppState>().fetchMembers(widget.group.id);
    _liveTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _liveTicker?.cancel();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = context.read<AppState>().fetchMembers(widget.group.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final language = context.watch<AppState>().languageCode;
    final text = (String key) => AppText.text(language, key);
    return Scaffold(
      appBar: AppBar(
        title: Text(g.title),
        actions: [
          if (widget.joined)
            IconButton(
              tooltip: text('group_chat'),
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => GroupChatScreen(group: widget.group),
              )),
            ),
          IconButton(
            tooltip: text('refresh'),
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ],
      ),
      body: Column(
        children: [
          // 그룹 헤더
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: kCard, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                      color: kBrand.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14)),
                  child:
                      const Icon(Icons.groups_rounded, color: kBrand, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.title,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      if (g.slogan.isNotEmpty)
                        Text(g.slogan,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.grey[400], fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                          '${g.category} · ${g.memberCount} ${text('members')} · ${text('owner')} ${g.owner}',
                          style:
                              TextStyle(color: Colors.grey[500], fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(text('members'),
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<GroupMember>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(text('could_not_load_members'),
                              style: TextStyle(color: Colors.redAccent)),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _reload,
                            icon: const Icon(Icons.refresh),
                            label: Text(text('retry')),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final members = [
                  ...snap.data!
                ]..sort((a, b) => b.currentStudyMs.compareTo(a.currentStudyMs));
                if (members.isEmpty) {
                  return Center(
                      child: Text(text('no_members'),
                          style: TextStyle(color: Colors.grey[600])));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: members.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final m = members[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Stack(
                        children: [
                          CircleAvatar(
                            backgroundColor: kBrand.withValues(alpha: 0.2),
                            child: Text(
                                m.nickname.isNotEmpty
                                    ? m.nickname.characters.first
                                    : '?',
                                style: const TextStyle(color: kBrand)),
                          ),
                          if (m.studying)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Colors.greenAccent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: const Color(0xFF0D0D0F), width: 2),
                                ),
                              ),
                            ),
                        ],
                      ),
                      title: Text(m.nickname,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(m.category,
                          style:
                              TextStyle(color: Colors.grey[600], fontSize: 12)),
                      trailing: Text(fmtMs(m.currentStudyMs),
                          style: const TextStyle(
                              color: Colors.grey,
                              fontFeatures: [FontFeature.tabularFigures()])),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
