import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../app_text.dart';
import '../models.dart';
import '../main.dart' show kBrand, kCard;

class GroupChatScreen extends StatefulWidget {
  final Group group;
  const GroupChatScreen({super.key, required this.group});

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final _controller = TextEditingController();
  final _listController = ScrollController();
  late Future<List<GroupMessage>> _messages;
  Future<List<GroupMessage>>? _positionedFuture;
  bool _sending = false;
  GroupMessage? _replyTarget;

  String _t(String key) =>
      AppText.text(context.read<AppState>().languageCode, key);

  @override
  void initState() {
    super.initState();
    _messages = context.read<AppState>().fetchGroupMessages(widget.group.id);
  }

  @override
  void dispose() {
    _controller.dispose();
    _listController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _messages = context.read<AppState>().fetchGroupMessages(widget.group.id);
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context
          .read<AppState>()
          .sendGroupMessage(widget.group.id, text, replyTo: _replyTarget);
      _controller.clear();
      setState(() => _replyTarget = null);
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_t('could_not_send_message')}: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _chooseReaction(GroupMessage message) async {
    if (message.id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('cannot_react'))),
      );
      return;
    }
    final emoji = await _pickEmoji();
    if (emoji == null || !mounted) return;
    await _toggleReaction(message, emoji);
  }

  Future<void> _toggleReaction(GroupMessage message, String emoji) async {
    final state = context.read<AppState>();
    final userId = state.currentUserId;
    final shouldRemove =
        userId != null && (message.reactions[emoji]?.contains(userId) ?? false);
    try {
      if (shouldRemove) {
        await state.removeGroupMessageReaction(
            widget.group.id, message.id, emoji);
      } else {
        await state.addGroupMessageReaction(widget.group.id, message.id, emoji);
      }
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  '${_t(shouldRemove ? 'could_not_remove_reaction' : 'could_not_add_reaction')}: $error')),
        );
      }
    }
  }

  Future<void> _deleteMessage(GroupMessage message) async {
    if (message.id.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('delete_message')),
        content: Text(_t('delete_message_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context
          .read<AppState>()
          .deleteGroupMessage(widget.group.id, message.id);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('message_deleted'))),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_t('could_not_delete_message')}: $error')),
        );
      }
    }
  }

  Future<String?> _pickEmoji() => showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final item in _emojis)
                  IconButton(
                    tooltip: item,
                    onPressed: () => Navigator.pop(context, item),
                    icon: Text(item, style: const TextStyle(fontSize: 28)),
                  ),
              ],
            ),
          ),
        ),
      );

  void _insertEmoji(String emoji) {
    final oldValue = _controller.value;
    final selection = oldValue.selection;
    final start = selection.isValid ? selection.start : oldValue.text.length;
    final end = selection.isValid ? selection.end : oldValue.text.length;
    final text = oldValue.text.replaceRange(start, end, emoji);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  static const _emojis = ['👍', '❤️', '😂', '😮', '😢', '🔥', '🎉'];

  void _showFullImage(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 5,
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Text(
                    _t('image_error'),
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: IconButton.filledTonal(
                tooltip: _t('close_image'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendImage() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      const imageTypes = XTypeGroup(
        label: 'Images',
        extensions: ['jpg', 'jpeg', 'png'],
      );
      final file = await openFile(acceptedTypeGroups: [imageTypes]);
      if (file == null || !mounted) return;
      final extension = file.name.split('.').last.toLowerCase();
      final contentType = switch (extension) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        _ => null,
      };
      if (contentType == null) {
        throw const FormatException('Choose a JPG or PNG image.');
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        throw const FormatException('The selected image is empty.');
      }
      await context.read<AppState>().sendGroupImageMessage(
            widget.group.id,
            bytes,
            contentType,
            extension,
            caption: _controller.text.trim().isEmpty
                ? _t('photo')
                : _controller.text.trim(),
            replyTo: _replyTarget,
          );
      _controller.clear();
      setState(() => _replyTarget = null);
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_t('could_not_send_image')}: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text('${widget.group.title} ${_t('group_chat')}'),
          actions: [
            IconButton(
              tooltip: _t('refresh'),
              onPressed: _reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: FutureBuilder<List<GroupMessage>>(
                future: _messages,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                                '${_t('could_not_load_chat')}: ${snapshot.error}',
                                textAlign: TextAlign.center,
                                style:
                                    const TextStyle(color: Colors.redAccent)),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _reload,
                              icon: const Icon(Icons.refresh),
                              label: Text(_t('retry')),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final messages = snapshot.data ?? const <GroupMessage>[];
                  if (!identical(_positionedFuture, _messages)) {
                    _positionedFuture = _messages;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (_listController.hasClients) {
                        _listController.jumpTo(
                          _listController.position.maxScrollExtent,
                        );
                      }
                    });
                  }
                  if (messages.isEmpty) {
                    return Center(
                      child: Text(_t('no_messages'),
                          style: TextStyle(color: Colors.grey[600])),
                    );
                  }
                  return ListView.separated(
                    controller: _listController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: kCard,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (message.replyTo != null) ...[
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                  border: const Border(
                                    left: BorderSide(color: kBrand, width: 3),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(message.replyTo!.sender,
                                        style: const TextStyle(
                                            color: kBrand,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12)),
                                    const SizedBox(height: 2),
                                    Text(
                                      message.replyTo!.deleted
                                          ? _t('deleted_message')
                                          : message.replyTo!.text.isNotEmpty
                                              ? message.replyTo!.text
                                              : _t('photo'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: Colors.grey[400],
                                          fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            Text(message.sender,
                                style: const TextStyle(
                                    color: kBrand,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(
                              message.deleted
                                  ? _t('message_deleted')
                                  : message.text,
                              style: message.deleted
                                  ? TextStyle(
                                      color: Colors.grey[500],
                                      fontStyle: FontStyle.italic,
                                    )
                                  : null,
                            ),
                            if (!message.deleted &&
                                message.image.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: InkWell(
                                  onTap: () => _showFullImage(message.image),
                                  child: Image.network(
                                    message.thumbnail.isNotEmpty
                                        ? message.thumbnail
                                        : message.image,
                                    width: 360,
                                    height: 240,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        Text(_t('image_error')),
                                  ),
                                ),
                              ),
                            ],
                            if (message.time.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(message.time,
                                  style: TextStyle(
                                      color: Colors.grey[600], fontSize: 11)),
                            ],
                            if (!message.deleted &&
                                message.reactions.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children:
                                    message.reactions.entries.map((entry) {
                                  final selected = entry.value.contains(
                                      context.read<AppState>().currentUserId);
                                  return FilterChip(
                                    visualDensity: VisualDensity.compact,
                                    selected: selected,
                                    label: Text(
                                        '${entry.key} ${entry.value.length}'),
                                    onSelected: (_) =>
                                        _toggleReaction(message, entry.key),
                                  );
                                }).toList(),
                              ),
                            ],
                            if (!message.deleted)
                              Align(
                                alignment: Alignment.centerRight,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: _t('reply'),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => setState(
                                          () => _replyTarget = message),
                                      icon: const Icon(Icons.reply),
                                    ),
                                    if (message.senderUserId > 0 &&
                                        message.senderUserId ==
                                            context
                                                .read<AppState>()
                                                .currentUserId)
                                      IconButton(
                                        tooltip: _t('delete_message'),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () =>
                                            _deleteMessage(message),
                                        icon: const Icon(Icons.delete_outline),
                                      ),
                                    IconButton(
                                      tooltip: _t('add_reaction'),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => _chooseReaction(message),
                                      icon: const Icon(
                                          Icons.add_reaction_outlined),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_replyTarget != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: kCard,
                          borderRadius: BorderRadius.circular(10),
                          border: const Border(
                              left: BorderSide(color: kBrand, width: 3)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${_t('replying_to')} ${_replyTarget!.sender}: ${_replyTarget!.text.isNotEmpty ? _replyTarget!.text : _t('photo')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: Colors.grey[300], fontSize: 12),
                              ),
                            ),
                            IconButton(
                              tooltip: _t('cancel_reply'),
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  setState(() => _replyTarget = null),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: _t('insert_emoji'),
                          onPressed: _sending
                              ? null
                              : () async {
                                  final emoji = await _pickEmoji();
                                  if (emoji != null && mounted)
                                    _insertEmoji(emoji);
                                },
                          icon: const Icon(Icons.emoji_emotions_outlined),
                        ),
                        IconButton(
                          tooltip: _t('attach_image'),
                          onPressed: _sending ? null : _sendImage,
                          icon: const Icon(Icons.image_outlined),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: _t('write_message'),
                              filled: true,
                              fillColor: kCard,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _sending ? null : _send,
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}
