import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';

class LanguageSettingsButton extends StatelessWidget {
  const LanguageSettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppState>().languageCode;
    return IconButton(
      tooltip: AppText.text(language, 'settings'),
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final state = context.read<AppState>();
          return AlertDialog(
            title: Text(AppText.text(language, 'settings')),
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: Text(AppText.text(language, 'language')),
                  ),
                ),
                _LanguageChoice(
                  label: AppText.text(language, 'english'),
                  selected: state.languageCode == 'en',
                  onTap: () => _select(dialogContext, state, 'en'),
                ),
                _LanguageChoice(
                  label: AppText.text(language, 'turkish'),
                  selected: state.languageCode == 'tr',
                  onTap: () => _select(dialogContext, state, 'tr'),
                ),
                _LanguageChoice(
                  label: AppText.text(language, 'kurmanji'),
                  selected: state.languageCode == 'ku',
                  onTap: () => _select(dialogContext, state, 'ku'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static void _select(BuildContext context, AppState state, String code) {
    state.setLanguage(code);
    Navigator.pop(context);
  }
}

class _LanguageChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
        leading: selected ? const Icon(Icons.check) : const SizedBox(width: 24),
        title: Text(label),
        onTap: onTap,
      );
}
