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
      tooltip: AppText.text(language, 'language'),
      icon: const Icon(Icons.language, size: 26),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final state = context.read<AppState>();
          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.language),
                const SizedBox(width: 12),
                Text(AppText.text(language, 'language')),
              ],
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LanguageChoice(
                  label: 'Türkçe',
                  selected: state.languageCode == 'tr',
                  onTap: () => _select(dialogContext, state, 'tr'),
                ),
                _LanguageChoice(
                  label: 'Kurdî (Kurmancî)',
                  selected: state.languageCode == 'ku',
                  onTap: () => _select(dialogContext, state, 'ku'),
                ),
                _LanguageChoice(
                  label: 'English',
                  selected: state.languageCode == 'en',
                  onTap: () => _select(dialogContext, state, 'en'),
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
        selected: selected,
        leading: selected ? const Icon(Icons.check) : const SizedBox(width: 24),
        title: Text(label),
        onTap: onTap,
      );
}
