import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../main.dart' show kBrand;
import '../models.dart';
import '../ypt_api.dart';

enum GroupJoinOutcome { cancelled, joined, pendingApproval }

/// Fetches `gji` (GET /logs/group/members/v2) and joins [group]:
/// - plain groups join directly,
/// - password (`hp`), approval (`ua`), nickname rule (`nr`) and dynamic
///   per-group questions (`qs`) open a dialog first.
/// Never shows a SnackBar on success.
Future<GroupJoinOutcome> joinGroupWithFlow(
  BuildContext context,
  Group group, {
  void Function(bool busy)? onBusy,
}) async {
  final app = context.read<AppState>();
  GroupJoinRequirements reqs;
  onBusy?.call(true);
  try {
    reqs = await app.fetchGroupJoinRequirements(group.id);
  } catch (_) {
    reqs = const GroupJoinRequirements();
  }
  if (!context.mounted) return GroupJoinOutcome.cancelled;
  if (!group.hasPassword && !reqs.hasRequirements) {
    try {
      final joined = await app.joinGroup(group.id);
      return joined
          ? GroupJoinOutcome.joined
          : GroupJoinOutcome.pendingApproval;
    } finally {
      onBusy?.call(false);
    }
  }
  onBusy?.call(false);
  return showGroupJoinFlowDialog(context, group, requirements: reqs);
}

Future<GroupJoinOutcome> showGroupJoinFlowDialog(
  BuildContext context,
  Group group, {
  GroupJoinRequirements requirements = const GroupJoinRequirements(),
}) async {
  final result = await showDialog<GroupJoinOutcome>(
    context: context,
    builder: (_) => _GroupJoinDialog(group: group, reqs: requirements),
  );
  return result ?? GroupJoinOutcome.cancelled;
}

class _GroupJoinDialog extends StatefulWidget {
  final Group group;
  final GroupJoinRequirements reqs;
  const _GroupJoinDialog({required this.group, required this.reqs});

  @override
  State<_GroupJoinDialog> createState() => _GroupJoinDialogState();
}

class _GroupJoinDialogState extends State<_GroupJoinDialog> {
  final TextEditingController _passwordController = TextEditingController();
  late final TextEditingController _nicknameController;
  late final List<TextEditingController> _answerControllers;
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  bool get _needsNickname => widget.reqs.nicknameRule.trim().isNotEmpty;
  bool get _isRequest =>
      widget.reqs.usesApproval || widget.reqs.questions.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _nicknameController = TextEditingController(
      text: context.read<AppState>().user?.nickname ?? '',
    );
    _answerControllers = [
      for (var i = 0; i < widget.reqs.questions.length; i++)
        TextEditingController(),
    ];
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _nicknameController.dispose();
    for (final c in _answerControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final app = context.read<AppState>();
    String text(String key) => AppText.text(app.languageCode, key);
    final password = _passwordController.text.trim();
    if (widget.group.hasPassword && password.isEmpty) {
      setState(() => _error = text('enter_group_password'));
      return;
    }
    if (_answerControllers.any((c) => c.text.trim().isEmpty)) {
      setState(() => _error = text('answer_all_questions'));
      return;
    }
    if (_needsNickname && _nicknameController.text.trim().isEmpty) {
      setState(() => _error = text('nickname_empty_error'));
      return;
    }
    // Keys must stay verbatim from gji.qs (e.g. trailing spaces).
    final qa = <Map<String, String>>[
      for (var i = 0; i < widget.reqs.questions.length; i++)
        {widget.reqs.questions[i]: _answerControllers[i].text.trim()},
    ];
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final joined = await app.joinGroup(
        widget.group.id,
        password: widget.group.hasPassword ? password : null,
        nicknameOverride: _needsNickname ? _nicknameController.text : null,
        groupQaList: qa.isEmpty ? null : qa,
        knownUsesApproval: widget.reqs.usesApproval,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        joined ? GroupJoinOutcome.joined : GroupJoinOutcome.pendingApproval,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is YptApiException ? e.message : e.toString();
      String readable;
      if (msg == 'invalid_group_password' ||
          msg == '104' ||
          (widget.group.hasPassword &&
              e is YptApiException &&
              msg.toLowerCase().contains('password'))) {
        readable = text('invalid_group_password');
      } else {
        readable =
            '${text('could_not_join_group')}: ${AppText.formatError(app.languageCode, e)}';
      }
      setState(() {
        _error = readable;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppState>().languageCode;
    String text(String key) => AppText.text(language, key);
    final reqs = widget.reqs;

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            _isRequest ? Icons.how_to_reg_outlined : Icons.lock_outline,
            size: 20,
            color: Colors.amber[300],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text(_isRequest ? 'join_request_title' : 'enter_group_password'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.group.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey[400], fontSize: 13),
              ),
              if (reqs.usesApproval) ...[
                const SizedBox(height: 10),
                Text(
                  text('group_requires_approval'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                ),
              ],
              if (widget.group.hasPassword) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  autofocus: true,
                  obscureText: _obscure,
                  enabled: !_submitting,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: text('group_password_hint'),
                    prefixIcon: const Icon(Icons.key_outlined),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
              if (_needsNickname) ...[
                const SizedBox(height: 14),
                Text(
                  '${text('nickname_rule_label')}: ${reqs.nicknameRule.trim()}',
                  style: TextStyle(color: Colors.grey[400], fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _nicknameController,
                  enabled: !_submitting,
                  decoration: InputDecoration(
                    labelText: text('group_nickname_label'),
                    prefixIcon: const Icon(Icons.badge_outlined),
                  ),
                ),
              ],
              for (var i = 0; i < reqs.questions.length; i++) ...[
                const SizedBox(height: 14),
                Text(
                  reqs.questions[i].trim(),
                  style: const TextStyle(fontSize: 13.5),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _answerControllers[i],
                  enabled: !_submitting,
                  decoration: InputDecoration(hintText: text('enter_your_answer')),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style:
                      const TextStyle(color: Colors.redAccent, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(GroupJoinOutcome.cancelled),
          child: Text(text('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kBrand),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(text(_isRequest ? 'submit_join_request' : 'join')),
        ),
      ],
    );
  }
}
