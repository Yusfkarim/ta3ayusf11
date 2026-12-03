import "dart:async";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:provider/provider.dart";

import "../services/auth_service.dart";
import "../services/language_service.dart";
import "../services/public_chat_service.dart";
import "../theme/app_theme.dart";
import "../widgets/user_avatar.dart";

/// Native public chat: one single chat shared by all members.
///
/// Messages are stored on the app's own backend (SQLite + REST + WebSocket)
/// through [PublicChatService]. Nothing here uses Firestore or a WebView:
/// history loads on open with pagination, new messages arrive live over the
/// WebSocket, and everyone sees the same messages in the same order.
///
/// A user may edit or delete only their own messages (long-press); the
/// backend enforces ownership, so other users' messages can only be copied.
class PublicChatScreen extends StatefulWidget {
  /// Optional overrides for tests: a fake [PublicChatService] and the
  /// current user's id, so the screen can be pumped without Firebase.
  const PublicChatScreen({super.key, this.chatService, this.currentUserId});

  final PublicChatService? chatService;
  final String? currentUserId;

  @override
  State<PublicChatScreen> createState() => _PublicChatScreenState();
}

/// One row in the message list: either a day separator or a message bubble.
class _ChatRow {
  final PublicChatMessage? message;
  final String? dateLabel;

  /// True when the next (newer) message is from the same sender on the same
  /// day: the bubble is grouped (tighter spacing only; the sender name and
  /// avatar stay visible on every message so senders never blur together).
  final bool compact;

  const _ChatRow.message(this.message, {this.compact = false})
      : dateLabel = null;
  const _ChatRow.separator(this.dateLabel)
      : message = null,
        compact = false;

  bool get isSeparator => dateLabel != null;
}

class _PublicChatScreenState extends State<PublicChatScreen> {
  late final PublicChatService _service;
  AuthService? _authService;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  List<PublicChatMessage> _messages = [];
  StreamSubscription<List<PublicChatMessage>>? _messagesSubscription;
  StreamSubscription<bool>? _isOwnerSubscription;
  StreamSubscription<bool>? _isBlockedSubscription;
  Timer? _healthTimer;

  /// Message being replied to; shows the quoted bar above the input.
  PublicChatMessage? _replyTarget;

  /// True when the current user is a chat owner (moderator).
  bool _isOwner = false;

  /// True when the current user is blocked from the public chat.
  bool _isBlocked = false;

  /// Ids already shown: rows with these ids never animate again.
  final Set<String> _seenMessageIds = {};

  /// Ids of freshly arrived messages waiting for their entrance animation.
  final Set<String> _animatingIds = {};

  bool _initialLoadDone = false;

  /// Keys for scroll-to-message (tap a quoted preview to jump to the
  /// original). Only rows ever built get a key.
  final Map<String, GlobalKey> _messageKeys = {};

  /// Id of the message currently flashing after a jump-to-original.
  String? _highlightedMessageId;
  Timer? _highlightTimer;

  /// True while a jump-to-original fetch is in flight; [_jumpingReplyId]
  /// is the id of the reply whose quoted preview was tapped, so only its
  /// preview shows the small loading spinner.
  bool _isJumping = false;
  String? _jumpingReplyId;

  bool _isLoading = true;
  bool _isSending = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _service = widget.chatService ?? PublicChatService();
    if (widget.currentUserId == null) _authService = AuthService();
    _isOwner = _service.isOwner;
    _isOwnerSubscription = _service.isOwnerStream.listen((value) {
      if (!mounted) return;
      setState(() => _isOwner = value);
    });
    _isBlocked = _service.isBlocked;
    _isBlockedSubscription = _service.isBlockedStream.listen((value) {
      if (!mounted) return;
      setState(() => _isBlocked = value);
    });
    _messagesSubscription = _service.messagesStream.listen((messages) {
      if (!mounted) return;
      final isNearBottom = _isNearBottom;
      final grew = messages.length > _messages.length;
      final lastIsOwn = messages.isNotEmpty &&
          messages.last.userId ==
              (widget.currentUserId ?? _authService?.currentUser?.uid);
      // Entrance animation: only messages that arrive after the first load
      // animate in; the initial history and paged-in older messages do not.
      final freshIds = messages
          .where((m) => !_seenMessageIds.contains(m.id))
          .map((m) => m.id)
          .toList();
      if (!_initialLoadDone) {
        _initialLoadDone = true;
      } else {
        _animatingIds.addAll(freshIds);
      }
      _seenMessageIds.addAll(freshIds);
      setState(() {
        _messages = messages;
        _isLoading = false;
        _error = null;
      });
      if (grew && (isNearBottom || lastIsOwn)) {
        _scrollToBottom();
      }
    });
    _connect();
    // If the live socket drops, try to bring it back while the screen is open.
    _healthTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!mounted || _service.isConnected) return;
      try {
        await _service.connect();
        if (mounted) setState(() {});
      } catch (_) {
        // Stay on REST-loaded history; next tick retries.
      }
    });
  }

  Future<void> _connect() async {
    try {
      await _service.connect();
    } catch (_) {
      // Live socket unavailable: fall back to REST history so the chat
      // still opens and shows messages.
      try {
        final history = await _service.fetchHistory(limit: 50);
        if (!mounted) return;
        _seenMessageIds.addAll(history.map((m) => m.id));
        _initialLoadDone = true;
        setState(() {
          _messages = history;
          _hasMore = history.length >= 50;
          _isLoading = false;
        });
        _scrollToBottom();
      } catch (e) {
        if (!mounted) return;
        // A blocked user gets 403 from history: surface the blocked
        // notice (and disable the input) instead of a generic error.
        if (e is PublicChatException && e.isForbidden) {
          setState(() {
            _isLoading = false;
            _isBlocked = true;
          });
          return;
        }
        setState(() {
          _isLoading = false;
          _error = e.toString();
        });
      }
    }
  }

  bool get _isNearBottom {
    if (!_scrollController.hasClients) return true;
    return _scrollController.position.pixels < 120;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Scrolls a message into view when its row is already built.
  /// Retries briefly: after a jump the list needs a frame (or two) to
  /// build the newly merged rows before the key has a context.
  void _scrollToMessage(String id, [int attempt = 0]) {
    final context = _messageKeys[id]?.currentContext;
    if (context == null) {
      if (attempt < 10) {
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) _scrollToMessage(id, attempt + 1);
        });
      }
      return;
    }
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: 0.5,
    );
  }

  /// Telegram-style jump to the original of a quoted reply: instant when
  /// the original is already loaded, otherwise the around-window is
  /// fetched from the server, merged, and then jumped to — with a brief
  /// highlight on the target bubble. A missing (deleted) original shows a
  /// short snackbar and does nothing else.
  Future<void> _jumpToOriginal({
    required String targetId,
    required String fromMessageId,
    required LanguageService lang,
  }) async {
    if (_isJumping) return;
    if (_messages.any((m) => m.id == targetId)) {
      _scrollToMessage(targetId);
      _flashHighlight(targetId);
      return;
    }
    setState(() {
      _isJumping = true;
      _jumpingReplyId = fromMessageId;
    });
    try {
      final window = await _service.fetchAround(targetId);
      if (!mounted) return;
      // Pre-mark the window as seen so the merge does not animate it in.
      _seenMessageIds.addAll(window.map((m) => m.id));
      _service.mergeWindow(window);
      // Let the list rebuild, then jump to the (now merged) target.
      await _jumpToLoaded(targetId);
      if (!mounted) return;
      _flashHighlight(targetId);
    } on PublicChatException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.statusCode == 404
                ? _getOriginalNotFoundText(lang)
                : _getJumpFailedText(lang),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getJumpFailedText(lang))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isJumping = false;
          _jumpingReplyId = null;
        });
      }
    }
  }

  /// Jumps to a message that is in [_messages] but whose row may not be
  /// built yet (lazy ListView). Jumps in steps towards the estimated
  /// offset until the row is built, then centres it smoothly. Each step
  /// is an instant jumpTo, so the whole jump still feels instant; the
  /// final centring animates (~250 ms).
  Future<void> _jumpToLoaded(String id) async {
    double avgHeight = 84;
    double? lastOffset;
    int? lastNearestIndex;
    for (var attempt = 0; attempt < 10; attempt++) {
      if (_messageKeys[id]?.currentContext != null) {
        _scrollToMessage(id);
        return;
      }
      if (!_scrollController.hasClients) return;
      final targetIndex = _messages.indexWhere((m) => m.id == id);
      if (targetIndex == -1) return;
      final position = _scrollController.position;
      final offset = position.pixels;
      // Nearest built row to the target: refines the height estimate and
      // tells us which way (and how far) to jump next.
      int? nearestIndex;
      for (final entry in _messageKeys.entries) {
        if (entry.value.currentContext == null) continue;
        final idx = _messages.indexWhere((m) => m.id == entry.key);
        if (idx == -1) continue;
        if (nearestIndex == null ||
            (idx - targetIndex).abs() < (nearestIndex - targetIndex).abs()) {
          nearestIndex = idx;
        }
      }
      double nextOffset;
      if (nearestIndex != null &&
          lastOffset != null &&
          lastNearestIndex != null &&
          nearestIndex != lastNearestIndex) {
        final measured = (offset - lastOffset).abs() /
            (nearestIndex - lastNearestIndex).abs();
        if (measured > 20 && measured < 400) avgHeight = measured;
        nextOffset = offset + (targetIndex - nearestIndex) * avgHeight;
      } else {
        // First estimate: rows newer than the target (offset 0 = newest).
        nextOffset = _rowsAfter(targetIndex) * avgHeight;
      }
      lastOffset = offset;
      lastNearestIndex = nearestIndex;
      final maxExtent = position.maxScrollExtent;
      if (maxExtent <= 0) return;
      _scrollController.jumpTo(nextOffset.clamp(0.0, maxExtent));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    // Last resort: centre whatever is built (or nothing if still unbuilt).
    _scrollToMessage(id);
  }

  /// Number of list rows (messages + day separators) newer than the
  /// message at [messageIndex] — its distance from the bottom of the
  /// reversed list, used to estimate its scroll offset.
  int _rowsAfter(int messageIndex) {
    var rows = 0;
    for (var i = messageIndex + 1; i < _messages.length; i++) {
      rows++;
      if (!_isSameDay(_messages[i - 1].createdAt, _messages[i].createdAt)) {
        rows++;
      }
    }
    return rows;
  }

  /// Briefly flashes the target bubble after a jump, then clears it.
  void _flashHighlight(String id) {
    _highlightTimer?.cancel();
    setState(() => _highlightedMessageId = id);
    _highlightTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _highlightedMessageId = null);
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients ||
        _isLoadingMore ||
        !_hasMore ||
        _messages.isEmpty) {
      return;
    }
    // Reversed list: the oldest messages sit at maxScrollExtent.
    if (_scrollController.position.pixels >
        _scrollController.position.maxScrollExtent - 300) {
      _loadOlder();
    }
  }

  Future<void> _loadOlder() async {
    setState(() => _isLoadingMore = true);
    try {
      final older = await _service.fetchHistory(
        before: _messages.first.id,
        limit: 50,
      );
      if (!mounted) return;
      setState(() {
        _hasMore = older.length >= 50;
        _isLoadingMore = false;
      });
      _seenMessageIds.addAll(older.map((m) => m.id));
      _service.prependHistory(older);
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending || _isBlocked) return;
    setState(() => _isSending = true);
    try {
      await _service.sendMessage(text, replyToId: _replyTarget?.id);
      _messageController.clear();
      if (mounted) setState(() => _replyTarget = null);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      final lang = Provider.of<LanguageService>(context, listen: false);
      // A blocked user gets 403 from send: surface the blocked notice
      // (and disable the input) instead of a generic send failure.
      if (e is PublicChatException && e.isForbidden) {
        setState(() => _isBlocked = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getBlockedNoticeText(lang))),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getSendFailedText(lang))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  /// Long-press menu: Copy for every message; Edit and Delete only for the
  /// user's own messages (the server enforces this too).
  void _showMessageOptions(
    PublicChatMessage message,
    bool isOwnMessage,
    LanguageService lang,
  ) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.reply),
                title: Text(_getReplyText(lang)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _startReply(message);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: Text(_getCopyText(lang)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Clipboard.setData(ClipboardData(text: message.text));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(_getCopiedText(lang))),
                  );
                },
              ),
              if (isOwnMessage) ...[
                ListTile(
                  leading: const Icon(Icons.edit),
                  title: Text(_getEditText(lang)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _editMessage(message, lang);
                  },
                ),
              ],
              if (isOwnMessage || _isOwner) ...[
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: Text(
                    _getDeleteText(lang),
                    style: const TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _deleteMessage(message, lang);
                  },
                ),
              ],
              // Admin-only, never on the admin's own messages.
              if (_isOwner && !isOwnMessage) ...[
                ListTile(
                  leading: const Icon(Icons.block, color: Colors.red),
                  title: Text(
                    _getBlockUserText(lang),
                    style: const TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _blockUser(message, lang);
                  },
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// Starts replying to [message]: shows the quoted bar above the input.
  void _startReply(PublicChatMessage message) {
    setState(() => _replyTarget = message);
  }

  Future<void> _editMessage(
    PublicChatMessage message,
    LanguageService lang,
  ) async {
    final controller = TextEditingController(text: message.text);
    final newText = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(_getEditText(lang)),
          content: TextField(
            controller: controller,
            textDirection: lang.textDirection,
            minLines: 1,
            maxLines: 4,
            autofocus: true,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_getCancelText(lang)),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: Text(_getSaveText(lang)),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (newText == null || newText.isEmpty || newText == message.text) return;
    try {
      await _service.editMessage(message.id, newText);
    } catch (e) {
      if (!mounted) return;
      final forbidden = e is PublicChatException && e.isForbidden;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            forbidden ? _getNotAllowedText(lang) : _getEditFailedText(lang),
          ),
        ),
      );
    }
  }

  Future<void> _deleteMessage(
    PublicChatMessage message,
    LanguageService lang,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(_getDeleteText(lang)),
          content: Text(_getDeleteConfirmText(lang)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_getCancelText(lang)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                _getDeleteText(lang),
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    try {
      await _service.deleteMessage(message.id);
    } catch (e) {
      if (!mounted) return;
      final forbidden = e is PublicChatException && e.isForbidden;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            forbidden ? _getNotAllowedText(lang) : _getDeleteFailedText(lang),
          ),
        ),
      );
    }
  }

  /// Admin-only: blocks the author of [message] from the public chat.
  /// Asks for confirmation first; the server enforces the admin role.
  Future<void> _blockUser(
    PublicChatMessage message,
    LanguageService lang,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(_getBlockUserText(lang)),
          content: Text(_getBlockUserConfirmText(lang)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_getCancelText(lang)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                _getBlockUserText(lang),
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    try {
      await _service.blockUser(message.userId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getUserBlockedText(lang))),
      );
    } catch (e) {
      if (!mounted) return;
      final forbidden = e is PublicChatException && e.isForbidden;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            forbidden ? _getNotAllowedText(lang) : _getBlockFailedText(lang),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _healthTimer?.cancel();
    _messagesSubscription?.cancel();
    _isOwnerSubscription?.cancel();
    _isBlockedSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context);
    final isDark = lang.isDarkMode;
    final currentUserId =
        widget.currentUserId ?? _authService?.currentUser?.uid ?? "";

    return Directionality(
      textDirection: lang.textDirection,
      child: Scaffold(
        backgroundColor:
            isDark ? const Color(0xFF1C1917) : const Color(0xFFF7F0E3),
        appBar: AppBar(
          backgroundColor: isDark ? AppDesign.darkSurface : Colors.white,
          elevation: 1,
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.1)
                    : Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                lang.isRTL ? Icons.arrow_forward_ios : Icons.arrow_back_ios_new,
                color: isDark ? Colors.white : Colors.black87,
                size: 20,
              ),
            ),
          ),
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF97316), Color(0xFFEA580C)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.groups, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getTitleText(lang),
                      style: lang.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _service.isConnected
                                ? Colors.green
                                : Colors.grey,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _getSubtitleText(lang),
                          style: lang.getTextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white54 : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            _buildMenOnlyBanner(isDark),
            if (_isBlocked) _buildBlockedBanner(lang, isDark),
            Expanded(child: _buildBody(lang, isDark, currentUserId)),
            _buildReplyBar(lang, isDark),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: isDark
                    ? AppDesign.darkSurfaceGradient
                    : AppDesign.surfaceGradient,
                border: AppDesign.edgeBorder(isDark: isDark),
                boxShadow: isDark
                    ? AppDesign.floatingShadowDark
                    : AppDesign.floatingShadow,
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        enabled: !_isBlocked,
                        textDirection: lang.textDirection,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: _getTypeMessageText(lang),
                          hintStyle: lang.getTextStyle(
                            color: isDark ? Colors.white38 : Colors.grey,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(25),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: isDark
                              ? Colors.white.withOpacity(0.1)
                              : Colors.grey[100],
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        style: lang.getTextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: (_isSending || _isBlocked) ? null : _sendMessage,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: AppDesign.pillButtonDecoration(
                          gradient: AppDesign.glossyButtonGradient,
                        ),
                        child: _isSending
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Men only" header banner shown at the top of the public chat.
  Widget _buildMenOnlyBanner(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : const Color(0xFFF97316).withValues(alpha: 0.08),
      child: const Text(
        'فقط للرجال',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Color(0xFFF97316),
        ),
      ),
    );
  }

  /// Notice shown to a blocked user; the input below is disabled too.
  Widget _buildBlockedBanner(LanguageService lang, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color:
          isDark ? Colors.red.withValues(alpha: 0.2) : Colors.red.withValues(alpha: 0.08),
      child: Row(
        children: [
          const Icon(Icons.block, color: Colors.red, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _getBlockedNoticeText(lang),
              style: lang.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    LanguageService lang,
    bool isDark,
    String currentUserId,
  ) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 64,
                color: isDark ? Colors.white24 : Colors.grey[300],
              ),
              const SizedBox(height: 16),
              Text(
                _getConnectionErrorText(lang),
                style: lang.getTextStyle(
                  color: isDark ? Colors.white38 : Colors.grey,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _error = null;
                  });
                  _connect();
                },
                child: Text(_getRetryText(lang)),
              ),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.06) : Colors.white,
                shape: BoxShape.circle,
                boxShadow: AppDesign.cardShadow,
              ),
              child: Icon(
                Icons.chat_bubble_outline,
                size: 48,
                color: isDark ? Colors.white24 : Colors.grey[400],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _getNoMessagesText(lang),
              style: lang.getTextStyle(
                color: isDark ? Colors.white38 : Colors.grey,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _getStartConversationText(lang),
              style: lang.getTextStyle(
                color: isDark ? Colors.white24 : Colors.grey[400],
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    final rows = _buildRows(lang);
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: rows.length + (_isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == rows.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(),
            ),
          );
        }
        // Reversed list: index 0 is the newest row at the bottom.
        final row = rows[rows.length - 1 - index];
        if (row.isSeparator) {
          return _buildDateSeparator(row.dateLabel!, lang, isDark);
        }
        final message = row.message!;
        final isOwnMessage = message.userId == currentUserId;
        final animate = _animatingIds.remove(message.id);
        final bubble = _buildMessageBubble(
          message,
          isOwnMessage,
          lang,
          isDark,
          compact: row.compact,
          messageKey: _messageKeys.putIfAbsent(message.id, () => GlobalKey()),
        );
        // Brief flash on the message jumped to from a quoted preview.
        final Widget rowWidget = _highlightedMessageId == message.id
            ? _JumpHighlight(child: bubble)
            : bubble;
        if (!animate) return rowWidget;
        return _MessageEntrance(child: rowWidget);
      },
    );
  }

  /// Chronological rows with a day separator whenever the day changes, and
  /// grouping flags for consecutive messages from the same sender.
  List<_ChatRow> _buildRows(LanguageService lang) {
    final rows = <_ChatRow>[];
    for (var i = 0; i < _messages.length; i++) {
      final message = _messages[i];
      final previous = i > 0 ? _messages[i - 1] : null;
      if (previous == null ||
          !_isSameDay(previous.createdAt, message.createdAt)) {
        rows.add(_ChatRow.separator(_formatDateLabel(message.createdAt, lang)));
      }
      final next = i + 1 < _messages.length ? _messages[i + 1] : null;
      final compact = next != null &&
          next.userId == message.userId &&
          _isSameDay(next.createdAt, message.createdAt);
      rows.add(_ChatRow.message(message, compact: compact));
    }
    return rows;
  }

  Widget _buildDateSeparator(String label, LanguageService lang, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Divider(
              color: isDark ? Colors.white12 : Colors.grey[300],
              height: 1,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey[200],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: lang.getTextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white60 : Colors.grey[600]!,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(
              color: isDark ? Colors.white12 : Colors.grey[300],
              height: 1,
            ),
          ),
        ],
      ),
    );
  }

  /// Quoted preview shown at the top of a reply bubble. Tapping it
  /// jumps to the original message (Telegram-style): instantly when it is
  /// loaded, otherwise the around-window is fetched first. While that
  /// fetch is in flight this preview shows a small spinner.
  Widget _buildReplyPreview(
    PublicChatReply replyTo,
    bool isOwnMessage,
    LanguageService lang,
    bool isDark, {
    required String fromMessageId,
    bool isJumping = false,
  }) {
    return GestureDetector(
      onTap: () => _jumpToOriginal(
        targetId: replyTo.id,
        fromMessageId: fromMessageId,
        lang: lang,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isOwnMessage
              ? Colors.white.withOpacity(0.15)
              : (isDark ? Colors.white.withOpacity(0.06) : Colors.grey[100]),
          borderRadius: BorderRadius.circular(8),
          border: const BorderDirectional(
            start: BorderSide(color: Color(0xFFF97316), width: 3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    replyTo.userName,
                    style: lang.getTextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color:
                          isOwnMessage ? Colors.white : const Color(0xFFF97316),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isJumping) ...[
                  const SizedBox(width: 6),
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              replyTo.text,
              style: lang.getTextStyle(
                fontSize: 12,
                color: isOwnMessage
                    ? Colors.white70
                    : (isDark ? Colors.white60 : Colors.grey[700]!),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  /// Quoted-reply composer bar above the input (Telegram-style). Slides
  /// and fades in/out with AnimatedSwitcher; hidden when nothing is being
  /// replied to.
  Widget _buildReplyBar(LanguageService lang, bool isDark) {
    final target = _replyTarget;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, animation) {
        return SizeTransition(
          sizeFactor: animation,
          axisAlignment: -1,
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child: target == null
          ? const SizedBox.shrink(key: ValueKey('no-reply'))
          : Container(
              key: const ValueKey('reply-bar'),
              width: double.infinity,
              color: isDark ? AppDesign.darkSurface : Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.reply,
                              size: 14,
                              color: Color(0xFFF97316),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                target.userName,
                                style: lang.getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFF97316),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          target.text,
                          style: lang.getTextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : Colors.grey[600]!,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _replyTarget = null),
                    icon: const Icon(Icons.close, size: 20),
                    color: isDark ? Colors.white54 : Colors.grey,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
    );
  }

  /// Display name for the current user's own messages: their profile
  /// name when known, otherwise the localized word for "You".
  String _ownDisplayName(LanguageService lang) {
    final name = _authService?.currentUser?.displayName;
    if (name != null && name.isNotEmpty) return name;
    return _getYouText(lang);
  }

  Widget _buildMessageBubble(
    PublicChatMessage message,
    bool isOwnMessage,
    LanguageService lang,
    bool isDark, {
    bool compact = false,
    GlobalKey? messageKey,
  }) {
    return GestureDetector(
      key: messageKey,
      onLongPress: () => _showMessageOptions(message, isOwnMessage, lang),
      child: Padding(
        // Every message gets clear breathing room from the next one, even
        // consecutive messages from the same sender.
        padding: EdgeInsets.only(bottom: compact ? 8 : 16),
        child: Row(
          mainAxisAlignment:
              isOwnMessage ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // The sender avatar is shown on every message from another
            // user, not just the first of a group.
            if (!isOwnMessage) ...[
              UserAvatar(
                userId: message.userId,
                userName: message.userName,
                storedPhotoUrl: message.userPhotoUrl,
                radius: 16,
                fontSize: 12,
                backgroundColor: Colors.grey,
                textColor: Colors.grey,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.78,
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: isOwnMessage
                        ? const LinearGradient(
                            colors: [Color(0xFFF97316), Color(0xFFEA580C)],
                          )
                        : null,
                    color: isOwnMessage
                        ? null
                        : (isDark ? AppDesign.darkSurface : Colors.white),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(isOwnMessage ? 20 : 4),
                      bottomRight: Radius.circular(isOwnMessage ? 4 : 20),
                    ),
                    border: isOwnMessage
                        ? null
                        : Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.grey[300]!,
                          ),
                    boxShadow: AppDesign.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: isOwnMessage
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      // The sender name is shown on every message so
                      // different users' messages never blur together.
                      Text(
                        isOwnMessage
                            ? _ownDisplayName(lang)
                            : message.userName,
                        style: lang.getTextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isOwnMessage
                              ? Colors.white70
                              : (isDark ? Colors.white70 : Colors.grey[600]!),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (message.replyTo != null) ...[
                        _buildReplyPreview(
                          message.replyTo!,
                          isOwnMessage,
                          lang,
                          isDark,
                          fromMessageId: message.id,
                          isJumping:
                              _isJumping && _jumpingReplyId == message.id,
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        message.text,
                        style: lang.getTextStyle(
                          fontSize: 14,
                          color: isOwnMessage
                              ? Colors.white
                              : (isDark ? Colors.white : Colors.black87),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatTime(message.createdAt),
                            style: TextStyle(
                              fontSize: 10,
                              color: isOwnMessage
                                  ? Colors.white70
                                  : (isDark ? Colors.white38 : Colors.grey),
                            ),
                          ),
                          if (message.editedAt != null) ...[
                            const SizedBox(width: 4),
                            Text(
                              '· ${_getEditedText(lang)}',
                              style: TextStyle(
                                fontSize: 10,
                                fontStyle: FontStyle.italic,
                                color: isOwnMessage
                                    ? Colors.white60
                                    : (isDark ? Colors.white38 : Colors.grey),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final hour = dateTime.hour.toString().padLeft(2, "0");
    final minute = dateTime.minute.toString().padLeft(2, "0");
    final timeStr = "$hour:$minute";

    if (dateTime.year == now.year &&
        dateTime.month == now.month &&
        dateTime.day == now.day) {
      return timeStr;
    }
    return "${dateTime.year}/${dateTime.month}/${dateTime.day} $timeStr";
  }

  String _formatDateLabel(DateTime dateTime, LanguageService lang) {
    final now = DateTime.now();
    if (_isSameDay(dateTime, now)) {
      return _getTodayText(lang);
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (_isSameDay(dateTime, yesterday)) {
      return _getYesterdayText(lang);
    }
    return "${dateTime.year}/${dateTime.month}/${dateTime.day}";
  }

  // Localization helpers

  String _getTitleText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "الدردشة العامة";
      case AppLanguage.kurdish:
        return "چاتی گشتی";
      case AppLanguage.english:
        return "Public Chat";
    }
  }

  String _getSubtitleText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "محادثة عامة للجميع";
      case AppLanguage.kurdish:
        return "گفتوگۆی گشتی بۆ هەمووان";
      case AppLanguage.english:
        return "Open chat for everyone";
    }
  }

  String _getTypeMessageText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "اكتب رسالتك...";
      case AppLanguage.kurdish:
        return "پەیامەکەت بنووسە...";
      case AppLanguage.english:
        return "Type your message...";
    }
  }

  String _getNoMessagesText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "لا توجد رسائل بعد";
      case AppLanguage.kurdish:
        return "هێشتا هیچ پەیامێک نییە";
      case AppLanguage.english:
        return "No messages yet";
    }
  }

  String _getStartConversationText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "كن أول من يبدأ المحادثة";
      case AppLanguage.kurdish:
        return "یەکەم کەس بە بۆ دەستپێکردنی گفتوگۆ";
      case AppLanguage.english:
        return "Be the first to start the conversation";
    }
  }

  String _getConnectionErrorText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تعذر الاتصال بالدردشة العامة. تحقق من اتصالك وحاول مجددا.";
      case AppLanguage.kurdish:
        return "پەیوەندی بە چاتی گشتییەوە نەکرا. پەیوەندییەکەت بپشکنە و دووبارە هەوڵبدەرەوە.";
      case AppLanguage.english:
        return "Could not connect to the public chat. Check your connection and try again.";
    }
  }

  String _getRetryText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "إعادة المحاولة";
      case AppLanguage.kurdish:
        return "دووبارە هەوڵبدەرەوە";
      case AppLanguage.english:
        return "Retry";
    }
  }

  String _getSendFailedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تعذر إرسال الرسالة، حاول مجددا.";
      case AppLanguage.kurdish:
        return "نەتوانرا پەیامەکە بنێردرێت، دووبارە هەوڵبدەرەوە.";
      case AppLanguage.english:
        return "Could not send the message, please try again.";
    }
  }

  String _getCopiedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تم نسخ الرسالة";
      case AppLanguage.kurdish:
        return "پەیامەکە کۆپی کرا";
      case AppLanguage.english:
        return "Message copied";
    }
  }

  String _getCopyText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "نسخ";
      case AppLanguage.kurdish:
        return "کۆپیکردن";
      case AppLanguage.english:
        return "Copy";
    }
  }

  String _getEditText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تعديل";
      case AppLanguage.kurdish:
        return "دەستکاریکردن";
      case AppLanguage.english:
        return "Edit";
    }
  }

  String _getDeleteText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "حذف";
      case AppLanguage.kurdish:
        return "سڕینەوە";
      case AppLanguage.english:
        return "Delete";
    }
  }

  String _getCancelText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "إلغاء";
      case AppLanguage.kurdish:
        return "هەڵپەساردن";
      case AppLanguage.english:
        return "Cancel";
    }
  }

  String _getSaveText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "حفظ";
      case AppLanguage.kurdish:
        return "پاشەکەوتکردن";
      case AppLanguage.english:
        return "Save";
    }
  }

  String _getDeleteConfirmText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "هل أنت متأكد من حذف هذه الرسالة؟";
      case AppLanguage.kurdish:
        return "دڵنیایت لە سڕینەوەی ئەم پەیامە؟";
      case AppLanguage.english:
        return "Are you sure you want to delete this message?";
    }
  }

  String _getNotAllowedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "لا يمكنك تعديل أو حذف رسائل الآخرين.";
      case AppLanguage.kurdish:
        return "ناتوانیت پەیامی کەسانی تر دەستکاری بکەیت یان بسڕیتەوە.";
      case AppLanguage.english:
        return "You can only edit or delete your own messages.";
    }
  }

  String _getEditFailedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تعذر تعديل الرسالة، حاول مجددا.";
      case AppLanguage.kurdish:
        return "نەتوانرا پەیامەکە دەستکاری بکرێت، دووبارە هەوڵبدەرەوە.";
      case AppLanguage.english:
        return "Could not edit the message, please try again.";
    }
  }

  String _getDeleteFailedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تعذر حذف الرسالة، حاول مجددا.";
      case AppLanguage.kurdish:
        return "نەتوانرا پەیامەکە بسڕدرێتەوە، دووبارە هەوڵبدەرەوە.";
      case AppLanguage.english:
        return "Could not delete the message, please try again.";
    }
  }

  String _getEditedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تم التعديل";
      case AppLanguage.kurdish:
        return "دەستکاریکراوە";
      case AppLanguage.english:
        return "edited";
    }
  }

  String _getBlockUserText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return 'حظر المستخدم';
      case AppLanguage.kurdish:
        return 'بلۆککردنی بەکارهێنەر';
      case AppLanguage.english:
        return 'Block user';
    }
  }

  String _getBlockUserConfirmText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return 'هل أنت متأكد من حظر هذا المستخدم من الدردشة العامة؟';
      case AppLanguage.kurdish:
        return 'دڵنیایت لە بلۆککردنی ئەم بەکارهێنەرە لە چاتی گشتی؟';
      case AppLanguage.english:
        return 'Are you sure you want to block this user from the public chat?';
    }
  }

  String _getUserBlockedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return 'تم حظر المستخدم';
      case AppLanguage.kurdish:
        return 'بەکارهێنەر بلۆک کرا';
      case AppLanguage.english:
        return 'User blocked';
    }
  }

  String _getBlockFailedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return 'تعذر حظر المستخدم، حاول مجددا.';
      case AppLanguage.kurdish:
        return 'نەتوانرا بەکارهێنەر بلۆک بکرێت، دووبارە هەوڵبدەرەوە.';
      case AppLanguage.english:
        return 'Could not block the user, please try again.';
    }
  }

  String _getBlockedNoticeText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return 'تم حظرك من الدردشة العامة ولا يمكنك إرسال الرسائل.';
      case AppLanguage.kurdish:
        return 'تۆ لە چاتی گشتی بلۆک کراویت و ناتوانیت پەیام بنێریت.';
      case AppLanguage.english:
        return 'You are blocked from the public chat and cannot send messages.';
    }
  }

  String _getYouText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return 'أنت';
      case AppLanguage.kurdish:
        return 'تۆ';
      case AppLanguage.english:
        return 'You';
    }
  }

  String _getReplyText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "رد";
      case AppLanguage.kurdish:
        return "وەڵامدانەوە";
      case AppLanguage.english:
        return "Reply";
    }
  }

  String _getOriginalNotFoundText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تعذّر العثور على الرسالة الأصلية";
      case AppLanguage.kurdish:
        return "نامە ئەسڵییەکە نەدۆزرایەوە";
      case AppLanguage.english:
        return "Original message not found";
    }
  }

  String _getJumpFailedText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "تعذّر الانتقال إلى الرسالة، حاول مجددا.";
      case AppLanguage.kurdish:
        return "نەتوانرا بچیتە سەر پەیامەکە، دووبارە هەوڵبدەرەوە.";
      case AppLanguage.english:
        return "Could not jump to the message, please try again.";
    }
  }

  String _getTodayText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "اليوم";
      case AppLanguage.kurdish:
        return "ئەمڕۆ";
      case AppLanguage.english:
        return "Today";
    }
  }

  String _getYesterdayText(LanguageService lang) {
    switch (lang.currentLanguage) {
      case AppLanguage.arabic:
        return "أمس";
      case AppLanguage.kurdish:
        return "دوێنێ";
      case AppLanguage.english:
        return "Yesterday";
    }
  }
}

/// One-shot entrance animation for freshly arrived messages: fades in while
/// sliding up a few pixels. The parent only wraps rows whose id is in
/// `_animatingIds`, so rebuilt or scrolled-back rows render without it.
class _MessageEntrance extends StatefulWidget {
  final Widget child;

  const _MessageEntrance({required this.child});

  @override
  State<_MessageEntrance> createState() => _MessageEntranceState();
}

class _MessageEntranceState extends State<_MessageEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Brief background flash on the message jumped to from a quoted preview:
/// fades in fast, then fades out over ~1 s in the app's teal. The parent
/// clears the highlight flag with a timer, so the flash is one-shot and
/// never restarts on rebuild.
class _JumpHighlight extends StatefulWidget {
  final Widget child;

  const _JumpHighlight({required this.child});

  @override
  State<_JumpHighlight> createState() => _JumpHighlightState();
}

class _JumpHighlightState extends State<_JumpHighlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Color?> _color;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _color = ColorTween(
      begin: const Color(0xFFF97316).withOpacity(0.22),
      end: const Color(0xFFF97316).withOpacity(0.0),
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _color,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            color: _color.value,
            borderRadius: BorderRadius.circular(16),
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
