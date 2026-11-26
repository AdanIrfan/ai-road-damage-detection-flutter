import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_config.dart';
import '../../core/api/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/format/labels.dart';
import '../../core/providers.dart';
import '../../core/realtime/chat_socket.dart';
import '../../core/realtime/ws_connect.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/chat.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/ui.dart';
import '../notifications/notifications_controller.dart';

class _Entry {
  const _Entry(this.contact, this.conversation);
  final ChatContact contact;
  final Conversation? conversation;
}

class _PendingMessage {
  const _PendingMessage(this.clientId, this.conversationId, this.body, [this.failed]);
  final String clientId;
  final String conversationId;
  final String body;
  final String? failed;
}

class _Thread {
  const _Thread(this.conversationId, this.messages, this.hasMore);
  final String conversationId;
  final List<ChatMessage> messages;
  final bool hasMore;
  _Thread copyWith({List<ChatMessage>? messages, bool? hasMore}) => _Thread(conversationId, messages ?? this.messages, hasMore ?? this.hasMore);
}

String _statusText(ConnectionStatus s) => switch (s) {
  ConnectionStatus.connecting => 'Connecting…',
  ConnectionStatus.open => 'Connected',
  ConnectionStatus.reconnecting => 'Reconnecting…',
  ConnectionStatus.stopped => 'Disconnected',
};

/// Admin–engineer chat. Admins see engineers, engineers see administrators. Each pair has its own
/// private conversation. Message text is always plain text (never interpreted as markup).
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.withUserId});

  final String? withUserId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  List<ChatContact> _contacts = const [];
  List<Conversation> _conversations = const [];
  bool _listLoading = true;
  String? _listError;
  _Thread? _thread;
  bool _threadLoading = false;
  String? _threadError;
  List<_PendingMessage> _pending = const [];
  final _draft = TextEditingController();
  final _draftFocus = FocusNode();
  final _scroll = ScrollController();
  ConnectionStatus _status = ConnectionStatus.connecting;
  String? _statusReason;
  bool _loadingEarlier = false;
  ChatSocketClient? _socket;
  int _openRequest = 0;

  @override
  void initState() {
    super.initState();
    _draft.addListener(() => setState(() {}));
    _loadLists().then((_) => _openSelected());
    _startSocket();
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.withUserId != widget.withUserId) _openSelected();
  }

  @override
  void dispose() {
    _socket?.stop();
    _draft.dispose();
    _draftFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _startSocket() {
    final transport = ref.read(sessionTransportProvider);
    final api = ref.read(authApiProvider);
    final client = ChatSocketClient(
      ChatSocketEvents(
        onStatus: (status, reason) {
          if (mounted) {
            setState(() {
              _status = status;
              _statusReason = reason;
            });
          }
        },
        onConnected: () {
          // Missed while disconnected: conversation order/previews and the open thread.
          _loadLists();
          final open = _thread;
          if (open != null) _catchUp(open.conversationId).catchError((Object _) {});
        },
        onMessage: _receive,
        onAck: (clientId, message) {
          if (!mounted) return;
          setState(() => _pending = _pending.where((p) => p.clientId != clientId).toList());
          _receive(message);
        },
        onError: (clientId, code, text) {
          if (clientId == null || !mounted) return;
          setState(() => _pending = [for (final p in _pending) p.clientId == clientId ? _PendingMessage(p.clientId, p.conversationId, p.body, text) : p]);
        },
      ),
      ChatSocketDeps(
        connect: () async {
          final uri = AppConfig.webSocketUri(chatWsPath);
          if (transport.isBrowser) return connectWebSocket(uri);
          final cookie = await transport.cookieHeaderFor(uri);
          return connectWebSocket(uri, headers: {'Origin': AppConfig.webOrigin, 'Cookie': ?cookie});
        },
        checkSession: () => api.me(),
      ),
    );
    _socket = client;
    client.start();
  }

  Future<void> _loadLists() async {
    try {
      final api = ref.read(chatApiProvider);
      final results = await Future.wait([api.contacts(), api.conversations()]);
      if (!mounted) return;
      setState(() {
        _contacts = results[0] as List<ChatContact>;
        _conversations = results[1] as List<Conversation>;
        _listError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _listError = errorMessage(error));
    } finally {
      if (mounted) setState(() => _listLoading = false);
    }
  }

  void _receive(ChatMessage message) {
    if (!mounted) return;
    setState(() {
      final t = _thread;
      if (t != null && t.conversationId == message.conversationId) _thread = t.copyWith(messages: mergeMessages(t.messages, [message]));
      final found = _conversations.where((c) => c.id == message.conversationId).firstOrNull;
      if (found != null) {
        _conversations = [found.withLastMessage(message), ..._conversations.where((c) => c.id != message.conversationId)];
      }
    });
    // A conversation someone else just started: reload to learn its contact.
    if (!_conversations.any((c) => c.id == message.conversationId)) _loadLists();
    _scrollToBottom();
    _markOpenConversationRead();
  }

  /// Fetches everything after the newest message we have (after a reconnect).
  Future<void> _catchUp(String conversationId) async {
    final current = _thread;
    if (current == null || current.conversationId != conversationId) return;
    var after = current.messages.isEmpty ? null : current.messages.last.id;
    for (var page = 0; page < 20; page++) {
      final result = await ref.read(chatApiProvider).messages(conversationId, after: after);
      if (!mounted) return;
      setState(() {
        final t = _thread;
        if (t != null && t.conversationId == conversationId) _thread = t.copyWith(messages: mergeMessages(t.messages, result.messages));
      });
      if (after == null || !result.hasMore || result.messages.isEmpty) break;
      after = result.messages.last.id;
    }
    _scrollToBottom();
  }

  List<_Entry> get _entries {
    final byContact = <String, _Entry>{};
    for (final c in _conversations) {
      byContact[c.contact.id] = _Entry(c.contact, c);
    }
    for (final c in _contacts) {
      byContact.putIfAbsent(c.id, () => _Entry(c, null));
    }
    return byContact.values.toList()..sort((a, b) {
      final t = (b.conversation?.lastMessageAt ?? '').compareTo(a.conversation?.lastMessageAt ?? '');
      return t != 0 ? t : a.contact.fullName.compareTo(b.contact.fullName);
    });
  }

  /// Opens (or creates) the conversation for the selected contact and loads its latest messages.
  Future<void> _openSelected() async {
    final contactId = widget.withUserId;
    final request = ++_openRequest;
    if (contactId == null) {
      setState(() => _thread = null);
      return;
    }
    setState(() {
      _threadLoading = true;
      _threadError = null;
    });
    try {
      final api = ref.read(chatApiProvider);
      final existing = _conversations.where((c) => c.contact.id == contactId).firstOrNull;
      final conversation = existing ?? await api.open(contactId);
      if (existing == null && mounted) setState(() => _conversations = [..._conversations, conversation]);
      final page = await api.messages(conversation.id);
      if (!mounted || request != _openRequest) return;
      setState(() => _thread = _Thread(conversation.id, page.messages, page.hasMore));
      _scrollToBottom();
      _markOpenConversationRead();
    } catch (error) {
      if (mounted && request == _openRequest) {
        setState(() {
          _thread = null;
          _threadError = errorMessage(error);
        });
      }
    } finally {
      if (mounted && request == _openRequest) setState(() => _threadLoading = false);
    }
  }

  /// The conversation on screen is being read: clear its (single) chat notification.
  void _markOpenConversationRead() {
    final id = _thread?.conversationId;
    if (id == null) return;
    if (WidgetsBinding.instance.lifecycleState case AppLifecycleState.paused || AppLifecycleState.hidden) return;
    ref
        .read(notificationsApiProvider)
        .markConversationRead(id)
        .then((count) => ref.read(unreadNotificationsProvider.notifier).set(count), onError: (Object _) {});
  }

  Future<void> _loadEarlier() async {
    final t = _thread;
    if (t == null || t.messages.isEmpty) return;
    setState(() => _loadingEarlier = true);
    try {
      final page = await ref.read(chatApiProvider).messages(t.conversationId, before: t.messages.first.id);
      if (!mounted) return;
      setState(() {
        final current = _thread;
        if (current != null && current.conversationId == t.conversationId) {
          _thread = current.copyWith(messages: mergeMessages(page.messages, current.messages), hasMore: page.hasMore);
        }
      });
    } catch (error) {
      if (mounted) setState(() => _threadError = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loadingEarlier = false);
    }
  }

  void _submit() {
    final t = _thread;
    final body = _draft.text.trim();
    final socket = _socket;
    if (t == null || body.isEmpty || body.length > chatMessageMaxLength || socket == null) return;
    final clientId = socket.send(t.conversationId, body);
    setState(() => _pending = [..._pending, _PendingMessage(clientId, t.conversationId, body)]);
    _draft.clear();
    _scrollToBottom();
  }

  void _retry(_PendingMessage item) {
    setState(() => _pending = [for (final p in _pending) p.clientId == item.clientId ? _PendingMessage(p.clientId, p.conversationId, p.body) : p]);
    _socket?.retry(item.clientId, item.conversationId, item.body);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _select(String? contactId) => context.go(contactId == null ? '/chat' : '/chat?with=${Uri.encodeComponent(contactId)}');

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final me = ref.watch(currentUserProvider);
    final counterpart = me.role == UserRole.ADMIN ? 'engineers' : 'administrators';
    final entries = _entries;
    final selectedId = widget.withUserId;
    final selected = entries.where((e) => e.contact.id == selectedId).firstOrNull;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.md;
    final height = (MediaQuery.sizeOf(context).height - (wide ? 260 : 300)).clamp(380.0, 900.0);

    final list = _Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(me.role == UserRole.ADMIN ? 'Engineers' : 'Administrators', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          Divider(height: 1, color: c.border),
          Expanded(
            child: _listLoading
                ? const Center(child: Spinner())
                : entries.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('No active $counterpart to message yet.', style: TextStyle(fontSize: 14, color: c.textMuted)),
                  )
                : ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
                    itemBuilder: (context, i) {
                      final e = entries[i];
                      final last = e.conversation?.lastMessage;
                      return Material(
                        color: e.contact.id == selectedId ? c.accentSoft : c.surface,
                        child: InkWell(
                          onTap: () => _select(e.contact.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        e.contact.fullName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    if (e.contact.status != AccountStatus.ACTIVE) const AppBadge('Deactivated', tone: BadgeTone.red),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  last == null ? 'No messages yet' : '${last.senderId == me.id ? 'You: ' : ''}${last.body}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: c.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );

    final threadPending = _pending.where((p) => p.conversationId == _thread?.conversationId).toList();
    final canSend = selected?.contact.status == AccountStatus.ACTIVE && _status != ConnectionStatus.stopped;
    final conversation = _Box(
      child: selectedId == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Choose someone to start or continue a conversation.', style: TextStyle(fontSize: 14, color: c.textMuted)),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      if (!wide) IconButton(tooltip: 'Back', onPressed: () => _select(null), icon: const Icon(LucideIcons.chevronLeft)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selected?.contact.fullName ?? 'Conversation',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            if (selected != null) Text(roleLabel(selected.contact.role), style: TextStyle(fontSize: 12, color: c.textMuted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: c.border),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_threadLoading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                            child: Center(child: Spinner()),
                          ),
                        if (_threadError != null) AppAlert(_threadError!),
                        if (_thread?.hasMore == true)
                          Center(
                            child: AppButton(
                              label: 'Load earlier messages',
                              variant: ButtonVariant.secondary,
                              loading: _loadingEarlier,
                              onPressed: _loadEarlier,
                            ),
                          ),
                        if (_thread != null && !_threadLoading && _thread!.messages.isEmpty && threadPending.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Text(
                              'No messages yet. Say hello.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 14, color: c.textMuted),
                            ),
                          ),
                        for (final m in _thread?.messages ?? const <ChatMessage>[])
                          _Bubble(mine: m.senderId == me.id, body: m.body, meta: formatDate(m.createdAtDate)),
                        for (final p in threadPending)
                          _Bubble(
                            mine: true,
                            body: p.body,
                            meta: p.failed ?? 'Sending…',
                            failed: p.failed != null,
                            onRetry: p.failed != null ? () => _retry(p) : null,
                          ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: c.border),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: selected != null && selected.contact.status != AccountStatus.ACTIVE
                      ? Text(
                          'This account is deactivated. You can read the history but not send new messages.',
                          style: TextStyle(fontSize: 14, color: c.textMuted),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: CallbackShortcuts(
                                // Enter sends, Shift+Enter makes a new line (keyboard users, desktop web).
                                bindings: {const SingleActivator(LogicalKeyboardKey.enter): _submit},
                                child: TextField(
                                  controller: _draft,
                                  focusNode: _draftFocus,
                                  enabled: canSend && _thread != null,
                                  minLines: 1,
                                  maxLines: 5,
                                  maxLength: chatMessageMaxLength,
                                  keyboardType: TextInputType.multiline,
                                  textInputAction: TextInputAction.newline,
                                  decoration: const InputDecoration(hintText: 'Write a message…', helperText: 'Enter to send, Shift+Enter for a new line'),
                                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) =>
                                      Text('$currentLength/$maxLength', style: TextStyle(fontSize: 12, color: c.textMuted)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 26),
                              child: AppButton(
                                label: 'Send',
                                icon: LucideIcons.send,
                                onPressed: !canSend || _thread == null || _draft.text.trim().isEmpty ? null : _submit,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
    );

    final dotColor = _status == ConnectionStatus.open ? Palette.sevLow : (_status == ConnectionStatus.stopped ? Palette.danger700 : Palette.sevMedium);
    return Gap(
      gap: 16,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          runSpacing: 8,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(header: true, child: Text('Messages', style: context.text.headlineSmall)),
                const SizedBox(height: 4),
                Text(
                  'Private conversations with $counterpart. Only the two of you can see a conversation.',
                  style: TextStyle(fontSize: 14, color: c.textMuted),
                ),
              ],
            ),
            Semantics(
              liveRegion: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(_statusText(_status), style: TextStyle(fontSize: 14, color: c.textMuted)),
                ],
              ),
            ),
          ],
        ),
        if (_statusReason != null) AppAlert(_statusReason!),
        if (_listError != null) AppAlert(_listError!),
        SizedBox(
          height: height,
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 304, child: list),
                    const SizedBox(width: 16),
                    Expanded(child: conversation),
                  ],
                )
              : (selectedId == null ? list : conversation),
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.civic.surface,
      border: Border.all(color: context.civic.border),
      borderRadius: BorderRadius.circular(Radii.lg),
    ),
    child: child,
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.mine, required this.body, required this.meta, this.failed = false, this.onRetry});

  final bool mine;
  final String body;
  final String meta;
  final bool failed;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.civic;
    final (bg, fg) = mine ? (failed ? (c.dangerSoft, c.danger) : (c.inverse, c.onInverse)) : (c.surfaceMuted, c.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * (MediaQuery.sizeOf(context).width >= Breakpoints.sm ? 0.5 : 0.8)),
          child: Column(
            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(Radii.xl),
                  border: failed ? Border.all(color: c.dangerBorder) : null,
                ),
                // Plain text only: never interpreted as HTML or markup.
                child: SelectableText(body, style: TextStyle(fontSize: 14, color: fg)),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(meta, style: TextStyle(fontSize: 12, color: failed ? c.danger : c.textMuted)),
                  if (onRetry != null) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: onRetry,
                      child: Text(
                        'Retry',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.danger, decoration: TextDecoration.underline),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
