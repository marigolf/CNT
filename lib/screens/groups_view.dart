import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../models.dart';
import '../main.dart' show kBrand, kCard;
import 'group_room_screen.dart';

class GroupsView extends StatefulWidget {
  const GroupsView({super.key});
  @override
  State<GroupsView> createState() => _GroupsViewState();
}

class _GroupsViewState extends State<GroupsView> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().loadGroups();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final text = (String key) => AppText.text(st.languageCode, key);
    final query = _query.trim().toLowerCase();
    bool matches(Group group) =>
        query.isEmpty ||
        group.title.toLowerCase().contains(query) ||
        group.owner.toLowerCase().contains(query) ||
        group.category.toLowerCase().contains(query);
    final joined = st.joinedGroups.where(matches).toList();
    final active = st.activeGroups.where(matches).toList();
    final browsable = st.groups.where(matches).toList();
    final joinedIds = st.joinedGroups.map((group) => group.id).toSet();
    return RefreshIndicator(
      onRefresh: () => context.read<AppState>().loadGroups(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: text('search_groups'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: text('clear_search'),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close),
                    ),
              filled: true,
              fillColor: kCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (st.groupsErrorText != null) ...[
            Text(st.groupsErrorText!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            const SizedBox(height: 12),
          ],
          if (joined.isNotEmpty) ...[
            _SectionTitle(text('my_groups')),
            ...joined.map((g) => _GroupCard(group: g, joined: true)),
            const SizedBox(height: 20),
          ],
          if (active.isNotEmpty) ...[
            _SectionTitle(text('active_groups')),
            ...active.map((group) =>
                _GroupCard(group: group, joined: joinedIds.contains(group.id))),
            const SizedBox(height: 20),
          ],
          _SectionTitle(text('browse_groups')),
          if (st.groupsLoading && st.groups.isEmpty && active.isEmpty)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator()))
          else if (browsable.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                  child: Text(
                      query.isEmpty
                          ? text('no_groups')
                          : text('no_matching_groups'),
                      style: TextStyle(color: Colors.grey[600]))),
            )
          else
            ...browsable.map((g) => _GroupCard(group: g, joined: false)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );
}

class _GroupCard extends StatefulWidget {
  final Group group;
  final bool joined;
  const _GroupCard({required this.group, required this.joined});

  @override
  State<_GroupCard> createState() => _GroupCardState();
}

class _GroupCardState extends State<_GroupCard> {
  bool _joining = false;

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      await context.read<AppState>().joinGroup(widget.group.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppText.text(
                context.read<AppState>().languageCode, 'joined_group'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                '${AppText.text(context.read<AppState>().languageCode, 'could_not_join_group')}: $error')),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final joined = widget.joined;
    final language = context.watch<AppState>().languageCode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: kCard,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => GroupRoomScreen(group: group, joined: joined))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                      color: kBrand.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.groups_rounded, color: kBrand),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 3),
                      Text(
                          '${group.category.isNotEmpty ? '${group.category} · ' : ''}'
                          '${AppText.text(language, 'owner')} ${group.owner}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(color: Colors.grey[500], fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (joined) ...[
                  const Icon(Icons.check_circle, size: 16, color: kBrand),
                  const SizedBox(width: 8),
                ] else ...[
                  TextButton(
                    onPressed: _joining ? null : _join,
                    child: _joining
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(AppText.text(language, 'join')),
                  ),
                ],
                Column(
                  children: [
                    const Icon(Icons.person, size: 14, color: Colors.grey),
                    Text('${group.memberCount}',
                        style:
                            TextStyle(color: Colors.grey[400], fontSize: 12)),
                  ],
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
