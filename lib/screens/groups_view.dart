import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../models.dart';
import '../main.dart' show kBrand, kCard;
import 'create_group_screen.dart';
import 'group_password_dialog.dart';
import 'group_room_screen.dart';

class GroupsView extends StatefulWidget {
  const GroupsView({super.key});
  @override
  State<GroupsView> createState() => _GroupsViewState();
}

class _GroupsViewState extends State<GroupsView> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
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
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() => _query = value);
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      context.read<AppState>().clearGroupSearch();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        context.read<AppState>().searchGroups(trimmed);
      }
    });
  }

  void _submitSearch(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      context.read<AppState>().clearGroupSearch();
    } else {
      context.read<AppState>().searchGroups(trimmed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    String text(String key) => AppText.text(st.languageCode, key);
    final query = _query.trim().toLowerCase();
    final isSearching = query.isNotEmpty;
    bool matches(Group group) =>
        query.isEmpty ||
        group.title.toLowerCase().contains(query) ||
        group.owner.toLowerCase().contains(query) ||
        group.category.toLowerCase().contains(query);
    final joined = st.joinedGroups.where(matches).toList();
    final joinedIds = st.joinedGroups.map((group) => group.id).toSet();

    return RefreshIndicator(
      onRefresh: () async {
        await st.loadGroups();
        if (isSearching && mounted) {
          await st.searchGroups(_query.trim());
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  onSubmitted: _submitSearch,
                  decoration: InputDecoration(
                    hintText: text('search_groups'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: text('clear_search'),
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchController.clear();
                              setState(() => _query = '');
                              context.read<AppState>().clearGroupSearch();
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
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: kBrand,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CreateGroupScreen(),
                  ),
                ),
                icon: const Icon(Icons.add, color: Colors.white, size: 18),
                label: Text(
                  text('create_group'),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (st.groupSectionErrors.containsKey('my_groups')) ...[
            _SectionTitle(text('my_groups')),
            _SectionError(
              error: st.groupSectionErrors['my_groups']!,
              onRetry: () => st.loadGroups(),
            ),
          ],
          if (joined.isNotEmpty) ...[
            _SectionTitle(text('my_groups')),
            ...joined.map((g) => _GroupCard(
                  group: g,
                  joined: true,
                  unreadCount: st.unreadCountForGroup(g.id),
                )),
            const SizedBox(height: 20),
          ],
          if (isSearching) ...[
            _SectionTitle(text('search_results')),
            if (st.searchLoading && st.searchResults.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (st.searchErrorText != null)
              _SectionError(
                error: st.searchErrorText!,
                onRetry: () => st.searchGroups(_query.trim()),
              )
            else if (st.searchResults.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    text('no_matching_groups'),
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
              )
            else ...[
              ...st.searchResults.map((g) {
                final isJoined = joinedIds.contains(g.id) || g.isMember;
                return _GroupCard(
                  group: g,
                  joined: isJoined,
                  unreadCount: isJoined ? st.unreadCountForGroup(g.id) : 0,
                );
              }),
              if (st.searchLoadMoreError != null)
                _SectionError(
                  error: st.searchLoadMoreError!,
                  onRetry: () => st.loadMoreSearchGroups(),
                ),
              if (st.searchHasMore)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: st.searchLoadingMore
                        ? const CircularProgressIndicator()
                        : OutlinedButton(
                            onPressed: () => st.loadMoreSearchGroups(),
                            child: Text(text('load_more')),
                          ),
                  ),
                ),
            ],
          ] else ...[
            _SectionTitle(text('browse_groups')),
            if (st.groupSectionErrors.containsKey('browse_groups'))
              _SectionError(
                error: st.groupSectionErrors['browse_groups']!,
                onRetry: () => st.loadGroups(),
              )
            else if (st.groupsLoading && st.groups.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (st.groups.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    text('no_groups'),
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
              )
            else ...[
              ...st.groups.map((g) {
                final isJoined = joinedIds.contains(g.id) || g.isMember;
                return _GroupCard(
                  group: g,
                  joined: isJoined,
                  unreadCount: isJoined ? st.unreadCountForGroup(g.id) : 0,
                );
              }),
              if (st.groupsLoadMoreError != null)
                _SectionError(
                  error: st.groupsLoadMoreError!,
                  onRetry: () => st.loadMoreGroups(),
                ),
              if (st.groupsHasMore)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: st.groupsLoadingMore
                        ? const CircularProgressIndicator()
                        : OutlinedButton(
                            onPressed: () => st.loadMoreGroups(),
                            child: Text(text('load_more')),
                          ),
                  ),
                ),
            ],
          ],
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
  final int unreadCount;
  const _GroupCard({
    required this.group,
    required this.joined,
    this.unreadCount = 0,
  });

  @override
  State<_GroupCard> createState() => _GroupCardState();
}

class _GroupCardState extends State<_GroupCard> {
  bool _joining = false;

  Future<void> _join() async {
    final app = context.read<AppState>();
    if (_joining) return;
    try {
      await joinGroupWithFlow(context, widget.group, onBusy: (busy) {
        if (mounted) setState(() => _joining = busy);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                '${AppText.text(app.languageCode, 'could_not_join_group')}: ${AppText.formatError(app.languageCode, error)}')),
      );
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final joined = widget.joined;
    final st = context.watch<AppState>();
    final language = st.languageCode;
    final pending = !joined && st.isGroupPendingApproval(group.id);
    final countText = group.joinedCount != null
        ? '${group.joinedCount}/${group.memberCount}'
        : '${group.memberCount}';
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
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                          color: kBrand.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.groups_rounded, color: kBrand),
                    ),
                    if (joined && widget.unreadCount > 0)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(group.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.bold)),
                          ),
                          if (group.hasPassword) ...[
                            const SizedBox(width: 4),
                            Tooltip(
                              message: AppText.text(
                                  language, 'password_protected_group'),
                              child: Icon(Icons.lock_outline,
                                  size: 14, color: Colors.amber[300]),
                            ),
                          ],
                        ],
                      ),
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
                ] else if (pending) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      AppText.text(language, 'pending_approval_badge'),
                      style: TextStyle(color: Colors.amber[300], fontSize: 12.5),
                    ),
                  ),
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
                    Text(countText,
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

class _SectionError extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _SectionError({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppState>().languageCode;
    final status = RegExp(r'HTTP \d{3}').firstMatch(error)?.group(0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: Colors.grey),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              [
                AppText.text(language, 'groups_load_failed'),
                if (status != null) status,
              ].join(' · '),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(AppText.text(language, 'retry')),
          ),
        ],
      ),
    );
  }
}
