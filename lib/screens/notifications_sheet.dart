import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../main.dart' show kBrand, kCard, kCard2;

Future<void> showNotificationsAndBackgroundDialog(BuildContext context) async {
  final app = context.read<AppState>();
  // Trigger a fresh check when opened.
  app.refreshNotifications(allowDesktopAlert: false);
  await showDialog<void>(
    context: context,
    builder: (_) => const _NotificationsDialog(),
  );
}

Future<void> _confirmDeleteAccount(BuildContext context) async {
  final app = context.read<AppState>();
  final navigator = Navigator.of(context);
  final deleted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ChangeNotifierProvider<AppState>.value(
      value: app,
      child: const _DeleteAccountDialog(),
    ),
  );
  if (deleted == true && navigator.mounted) {
    navigator.pop();
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _delete() async {
    final app = context.read<AppState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await app.deleteAccount();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            '${AppText.text(app.languageCode, 'delete_account_failed')}: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppState>().languageCode;
    String text(String key) => AppText.text(language, key);
    return AlertDialog(
      title: Text(text('delete_account_confirm_title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text('delete_account_confirm_body')),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(text('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
          onPressed: _busy ? null : _delete,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Text(text('delete_account')),
        ),
      ],
    );
  }
}

class _NotificationsDialog extends StatelessWidget {
  const _NotificationsDialog();

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    String text(String key) => AppText.text(st.languageCode, key);
    final unreadChatGroups = st.joinedGroups
        .where((g) => st.unreadCountForGroup(g.id) > 0)
        .toList();

    return AlertDialog(
      backgroundColor: kCard,
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      title: Row(
        children: [
          const Icon(Icons.notifications_outlined, color: kBrand),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text('notifications'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          if (st.unreadNotificationCount > 0)
            TextButton(
              onPressed: () => st.markAllNotificationsRead(),
              child: Text(
                text('mark_all_read'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          IconButton(
            tooltip: text('refresh'),
            onPressed: st.notificationsLoading
                ? null
                : () {
                    st.refreshNotifications(allowDesktopAlert: false);
                    st.refreshGroupChatBadges();
                  },
            icon: st.notificationsLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh, size: 20),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Unread group chat badges summary
              if (st.totalUnreadGroupMessages > 0) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: kBrand.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kBrand.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.mark_chat_unread_outlined,
                              size: 16, color: kBrand),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${text('new_group_messages_title')}: ${st.totalUnreadGroupMessages}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (unreadChatGroups.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          unreadChatGroups
                              .map((g) =>
                                  '${g.title} (${st.unreadCountForGroup(g.id)})')
                              .join(' · '),
                          style:
                              TextStyle(color: Colors.grey[300], fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // GET /user/notifications list
              if (st.notificationsError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    st.notificationsError!,
                    style:
                        const TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ),
              if (st.notifications.isEmpty && !st.notificationsLoading)
                Container(
                  padding: const EdgeInsets.symmetric(
                      vertical: 18, horizontal: 12),
                  decoration: BoxDecoration(
                    color: kCard2,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    text('no_notifications'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[500], fontSize: 13),
                  ),
                )
              else
                ...st.notifications.map((n) {
                  final unread = !st.seenNotificationIds.contains(n.id);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kCard2,
                      borderRadius: BorderRadius.circular(12),
                      border: unread
                          ? Border.all(
                              color: kBrand.withValues(alpha: 0.5), width: 1)
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (n.title.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              n.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        Text(
                          n.message.isNotEmpty ? n.message : n.id,
                          style: const TextStyle(fontSize: 13),
                        ),
                        if (n.createdAt.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            n.createdAt,
                            style: TextStyle(
                                color: Colors.grey[500], fontSize: 11),
                          ),
                        ],
                      ],
                    ),
                  );
                }),

              const SizedBox(height: 10),
              // Technical note on incoming FCM nudges
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.grey[400]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        text('nudge_fcm_limitation'),
                        style:
                            TextStyle(color: Colors.grey[400], fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),

              if (st.desktopShell.isSupported) ...[
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text(
                  text('desktop_background_settings'),
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(text('run_in_background_tray'),
                      style: const TextStyle(fontSize: 12.5)),
                  value: st.backgroundTrayEnabled,
                  onChanged: (v) => st.setBackgroundTrayEnabled(v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(text('launch_at_startup'),
                      style: const TextStyle(fontSize: 12.5)),
                  value: st.launchAtStartupEnabled,
                  onChanged: (v) => st.setLaunchAtStartupEnabled(v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(text('desktop_notifications_toggle'),
                      style: const TextStyle(fontSize: 12.5)),
                  value: st.desktopNotificationsEnabled,
                  onChanged: (v) => st.setDesktopNotificationsEnabled(v),
                ),
              ],

              if (st.user != null) ...[
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text(
                  text('account_section'),
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                    ),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: Text(text('delete_account')),
                    onPressed: () => _confirmDeleteAccount(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(text('done')),
        ),
      ],
    );
  }
}
