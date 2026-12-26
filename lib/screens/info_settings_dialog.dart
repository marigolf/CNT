import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../main.dart' show kBrand, kCard, kCard2;

/// Contact email shown in the `(i)` Info & Settings menu.
const String kContactEmail = 'forcnt.clone414@slmail.me';

Future<void> showInfoAndSettingsDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (_) => const _InfoAndSettingsDialog(),
  );
}

class _InfoAndSettingsDialog extends StatelessWidget {
  const _InfoAndSettingsDialog();

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    String text(String key) => AppText.text(st.languageCode, key);
    final email = kContactEmail.trim();

    return AlertDialog(
      backgroundColor: kCard,
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 16, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      title: Row(
        children: [
          const Icon(Icons.info_outline, color: kBrand),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text('info_and_settings'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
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
              // Contact section
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kCard2,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.mail_outline, size: 17, color: kBrand),
                        const SizedBox(width: 8),
                        Text(
                          text('contact_section'),
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      text('contact_hint'),
                      style: TextStyle(color: Colors.grey[400], fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    if (email.isEmpty)
                      Text(
                        text('contact_email_pending'),
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              email,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: text('copy'),
                            icon: const Icon(Icons.copy_outlined, size: 18),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: email));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(text('contact_email_copied')),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              Text(
                text('language'),
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const [
                    ('tr', 'turkish'),
                    ('ku', 'kurmanji'),
                    ('en', 'english'),
                  ])
                    ChoiceChip(
                      label: Text(text(entry.$2)),
                      selected: st.languageCode == entry.$1,
                      selectedColor: kBrand.withValues(alpha: 0.25),
                      onSelected: (_) => st.setLanguage(entry.$1),
                    ),
                ],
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
            '${AppText.text(app.languageCode, 'delete_account_failed')}: ${AppText.formatError(app.languageCode, e)}';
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
