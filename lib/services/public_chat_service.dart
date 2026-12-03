import "dart:async";
import "dart:convert";

import "package:firebase_auth/firebase_auth.dart";
import "package:http/http.dart" as http;
import "package:web_socket_channel/web_socket_channel.dart";

/// Quoted snapshot of the message being replied to.
///
/// The backend snapshots the original message at send time, so the preview
/// survives later edits or deletes of the original.
class PublicChatReply {
  final String id;
  final String text;
  final String userName;
  final String userId;

  const PublicChatReply({
    required this.id,
    required this.text,
    required this.userName,
    required this.userId,
  });

  factory PublicChatReply.fromJson(Map<String, dynamic> json) {
    return PublicChatReply(
      id: json["id"]?.toString() ?? "",
      text: json["text"]?.toString() ?? "",
      userName: json["userName"]?.toString() ?? "",
      userId: json["userId"]?.toString() ?? "",
    );
  }
}

/// A single message in the public chat.
///
/// Mirrors the JSON the public-chat backend returns:
/// `{id, userId, userName, userPhotoUrl, text, createdAt (ISO),
/// editedAt (ISO or null), replyTo (snapshot or null)}`.
class PublicChatMessage {
  final String id;
  final String userId;
  final String userName;
  final String? userPhotoUrl;
  final String text;
  final DateTime createdAt;

  /// Set when the author edited the message; null when never edited.
  final DateTime? editedAt;

  /// Quoted reply snapshot; null when the message is not a reply.
  final PublicChatReply? replyTo;

  const PublicChatMessage({
    required this.id,
    required this.userId,
    required this.userName,
    this.userPhotoUrl,
    required this.text,
    required this.createdAt,
    this.editedAt,
    this.replyTo,
  });

  factory PublicChatMessage.fromJson(Map<String, dynamic> json) {
    return PublicChatMessage(
      id: json["id"]?.toString() ?? "",
      userId: json["userId"]?.toString() ?? "",
      userName: json["userName"]?.toString() ?? "",
      userPhotoUrl: json["userPhotoUrl"] as String?,
      text: json["text"]?.toString() ?? "",
      createdAt: DateTime.tryParse(json["createdAt"]?.toString() ?? "") ??
          DateTime.now(),
      editedAt: json["editedAt"] == null
          ? null
          : DateTime.tryParse(json["editedAt"].toString()),
      replyTo: json["replyTo"] == null
          ? null
          : PublicChatReply.fromJson(
              json["replyTo"] as Map<String, dynamic>,
            ),
    );
  }

  PublicChatMessage copyWith({String? text, DateTime? editedAt}) {
    return PublicChatMessage(
      id: id,
      userId: userId,
      userName: userName,
      userPhotoUrl: userPhotoUrl,
      text: text ?? this.text,
      createdAt: createdAt,
      editedAt: editedAt ?? this.editedAt,
      replyTo: replyTo,
    );
  }
}

/// A user blocked from the public chat by an admin.
///
/// Mirrors the JSON the backend returns from
/// `GET /api/public-chat/admin/blocked`:
/// `{user_id, blocked_by, blocked_at (ISO or null)}`.
class PublicChatBlockedUser {
  final String userId;
  final String blockedBy;
  final DateTime? blockedAt;

  const PublicChatBlockedUser({
    required this.userId,
    required this.blockedBy,
    this.blockedAt,
  });

  factory PublicChatBlockedUser.fromJson(Map<String, dynamic> json) {
    return PublicChatBlockedUser(
      userId: json["user_id"]?.toString() ?? "",
      blockedBy: json["blocked_by"]?.toString() ?? "",
      blockedAt: json["blocked_at"] == null
          ? null
          : DateTime.tryParse(json["blocked_at"].toString()),
    );
  }
}

/// Thrown when the backend refuses an action (e.g. 403: not your message).
class PublicChatException implements Exception {
  final int statusCode;
  final String message;

  const PublicChatException(this.statusCode, this.message);

  bool get isForbidden => statusCode == 403;

  @override
  String toString() => 'PublicChatException($statusCode): $message';
}

/// Client for the app's own public-chat backend (SQLite + REST + WebSocket).
///
/// Nothing here touches Firestore: messages live only on the backend at
/// [baseUrl] and are authenticated with the user's Firebase ID token.
class PublicChatService {
  static const String baseUrl = "https://recovery-public-chat.fly.dev";
  static const String _wsUrl =
      "wss://recovery-public-chat.fly.dev/api/public-chat/ws";

  final _messagesController =
      StreamController<List<PublicChatMessage>>.broadcast();

  /// Chronological (oldest first) list of loaded messages.
  Stream<List<PublicChatMessage>> get messagesStream =>
      _messagesController.stream;

  final _isOwnerController = StreamController<bool>.broadcast();

  /// Emits whenever the current user's owner/admin role is (re)confirmed.
  Stream<bool> get isOwnerStream => _isOwnerController.stream;

  bool _isOwner = false;

  /// Whether the current user is a chat owner (moderator: may delete any
  /// message). Set from the WS hello event, with GET /me as a fallback.
  bool get isOwner => _isOwner;

  void _setIsOwner(bool value) {
    if (_isOwner == value) return;
    _isOwner = value;
    if (!_isOwnerController.isClosed) _isOwnerController.add(value);
  }

  final _isBlockedController = StreamController<bool>.broadcast();

  /// Emits whenever the current user's blocked state is (re)confirmed.
  Stream<bool> get isBlockedStream => _isBlockedController.stream;

  bool _isBlocked = false;

  /// Whether the current user is blocked from the public chat (admin-set,
  /// enforced server-side). Set from GET /me, with the WS hello event as a
  /// secondary source when it carries the flag.
  bool get isBlocked => _isBlocked;

  void _setIsBlocked(bool value) {
    if (_isBlocked == value) return;
    _isBlocked = value;
    if (!_isBlockedController.isClosed) _isBlockedController.add(value);
  }

  /// Asks the backend for the current user's role (GET /me).
  Future<void> fetchMe() async {
    final token = await _getToken();
    if (token == null) return;
    try {
      final res = await http.get(
        Uri.parse("$baseUrl/api/public-chat/me"),
        headers: {"Authorization": "Bearer $token"},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _setIsOwner(data["isOwner"] == true);
        _setIsBlocked(data["isBlocked"] == true);
      }
    } catch (_) {
      // Role stays as-is; the WS hello event is the primary source.
    }
  }

  final List<PublicChatMessage> _messages = [];

  /// Snapshot of the currently loaded messages, oldest first.
  List<PublicChatMessage> get messages => List.unmodifiable(_messages);

  WebSocketChannel? _channel;
  StreamSubscription? _wsSubscription;
  bool _connected = false;

  /// Whether the live WebSocket is currently connected.
  bool get isConnected => _connected;

  Future<String?> _getToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return user.getIdToken();
  }

  /// Loads a page of history, chronological (oldest first).
  ///
  /// Pass [before] (a message id) to page backwards: returns messages older
  /// than that id. [limit] defaults to 50.
  Future<List<PublicChatMessage>> fetchHistory({
    String? before,
    int limit = 50,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    final uri = Uri.parse("$baseUrl/api/public-chat/messages").replace(
      queryParameters: {
        if (before != null) "before": before,
        "limit": "$limit",
      },
    );
    final res = await http.get(
      uri,
      headers: {"Authorization": "Bearer $token"},
    );
    if (res.statusCode != 200) {
      if (res.statusCode == 403) {
        throw PublicChatException(
          res.statusCode,
          "Blocked from the public chat (${res.statusCode})",
        );
      }
      throw Exception("Failed to load history (${res.statusCode})");
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (data["messages"] as List? ?? [])
        .map((e) => PublicChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
    return list;
  }

  /// Fetches a window of messages centred on [id] (jump-to-original):
  /// up to [before] older + the target + up to [after] newer, in
  /// chronological (ascending) order, same JSON shape as history.
  /// Throws [PublicChatException] with status 404 when the target no
  /// longer exists (deleted or bad id).
  Future<List<PublicChatMessage>> fetchAround(
    String id, {
    int before = 25,
    int after = 25,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    final uri = Uri.parse(
      "$baseUrl/api/public-chat/messages/around/$id",
    ).replace(
      queryParameters: {"before": "$before", "after": "$after"},
    );
    final res = await http.get(
      uri,
      headers: {"Authorization": "Bearer $token"},
    );
    if (res.statusCode != 200) {
      throw PublicChatException(
        res.statusCode,
        "Failed to load messages around $id (${res.statusCode})",
      );
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data["messages"] as List? ?? [])
        .map((e) => PublicChatMessage.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Sends a message. Returns the created message as stored by the server.
  /// The live broadcast of the same message is de-duplicated by id.
  /// Pass [replyToId] to reply to a message; the server snapshots the
  /// original into the new message's replyTo field.
  Future<PublicChatMessage> sendMessage(
    String text, {
    String? replyToId,
  }) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    final res = await http.post(
      Uri.parse("$baseUrl/api/public-chat/messages"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({
        "text": text,
        if (replyToId != null) "replyToId": replyToId,
      }),
    );
    if (res.statusCode != 201) {
      throw PublicChatException(
        res.statusCode,
        "Failed to send message (${res.statusCode})",
      );
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final message = PublicChatMessage.fromJson(
      data["message"] as Map<String, dynamic>,
    );
    _addMessage(message);
    return message;
  }

  /// Edits one of the user's OWN messages. The server enforces ownership
  /// (403 when the message belongs to someone else).
  Future<PublicChatMessage> editMessage(String id, String text) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    final res = await http.patch(
      Uri.parse("$baseUrl/api/public-chat/messages/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({"text": text}),
    );
    if (res.statusCode != 200) {
      throw PublicChatException(
        res.statusCode,
        "Failed to edit message (${res.statusCode})",
      );
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final message = PublicChatMessage.fromJson(
      data["message"] as Map<String, dynamic>,
    );
    _updateMessage(message);
    return message;
  }

  /// Deletes one of the user's OWN messages. The server enforces ownership
  /// (403 when the message belongs to someone else).
  Future<void> deleteMessage(String id) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    // Send an (ignored) empty JSON body so the request always carries a
    // Content-Length: some proxies stall body-less DELETE requests.
    final res = await http.delete(
      Uri.parse("$baseUrl/api/public-chat/messages/$id"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({}),
    );
    if (res.statusCode != 200) {
      throw PublicChatException(
        res.statusCode,
        "Failed to delete message (${res.statusCode})",
      );
    }
    _removeMessage(id);
  }

  /// Blocks [userId] from the public chat (admin only). The server enforces
  /// the admin role (403 for non-admins, 400 for a bad user id).
  Future<void> blockUser(String userId) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    final res = await http.post(
      Uri.parse("$baseUrl/api/public-chat/admin/block"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({"user_id": userId}),
    );
    if (res.statusCode != 200) {
      throw PublicChatException(
        res.statusCode,
        "Failed to block user (${res.statusCode})",
      );
    }
  }

  /// Unblocks [userId] (admin only).
  Future<void> unblockUser(String userId) async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    final res = await http.post(
      Uri.parse("$baseUrl/api/public-chat/admin/unblock"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({"user_id": userId}),
    );
    if (res.statusCode != 200) {
      throw PublicChatException(
        res.statusCode,
        "Failed to unblock user (${res.statusCode})",
      );
    }
  }

  /// Lists the users currently blocked from the public chat (admin only).
  Future<List<PublicChatBlockedUser>> fetchBlockedUsers() async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    final res = await http.get(
      Uri.parse("$baseUrl/api/public-chat/admin/blocked"),
      headers: {"Authorization": "Bearer $token"},
    );
    if (res.statusCode != 200) {
      throw PublicChatException(
        res.statusCode,
        "Failed to load blocked users (${res.statusCode})",
      );
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data["blocked"] as List? ?? [])
        .map((e) => PublicChatBlockedUser.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Opens the live WebSocket. On connect the server sends
  /// `{type: "hello", isOwner}` then
  /// `{type: "history", messages: [last 50, chronological]}` and then
  /// broadcasts `{type: "message", message}` for each new message,
  /// `{type: "edited", message}` for edits and `{type: "deleted", id}`
  /// for deletes.
  Future<void> connect() async {
    final token = await _getToken();
    if (token == null) {
      throw Exception("Not signed in");
    }
    await disconnect();
    final uri = Uri.parse(
      "$_wsUrl?token=$token",
    );
    _channel = WebSocketChannel.connect(uri);
    _wsSubscription = _channel!.stream.listen(
      (event) {
        try {
          final data = jsonDecode(event as String) as Map<String, dynamic>;
          if (data["type"] == "hello") {
            _setIsOwner(data["isOwner"] == true);
            if (data.containsKey("isBlocked")) {
              _setIsBlocked(data["isBlocked"] == true);
            }
          } else if (data["type"] == "history") {
            final list = (data["messages"] as List? ?? [])
                .map(
                  (e) => PublicChatMessage.fromJson(e as Map<String, dynamic>),
                )
                .toList();
            _messages
              ..clear()
              ..addAll(list);
            _emit();
          } else if (data["type"] == "message") {
            _addMessage(
              PublicChatMessage.fromJson(
                data["message"] as Map<String, dynamic>,
              ),
            );
          } else if (data["type"] == "edited") {
            _updateMessage(
              PublicChatMessage.fromJson(
                data["message"] as Map<String, dynamic>,
              ),
            );
          } else if (data["type"] == "deleted") {
            _removeMessage(data["id"]?.toString() ?? "");
          }
        } catch (_) {
          // Ignore malformed frames; the stream stays alive.
        }
      },
      onDone: () => _connected = false,
      onError: (_) => _connected = false,
      cancelOnError: false,
    );
    _connected = true;
    // Role fallback in case the hello frame was missed.
    unawaited(fetchMe());
  }

  /// Merges a window of messages (e.g. from [fetchAround]) into the
  /// loaded list, in the correct order and without duplicates. Used by
  /// jump-to-original: the window lands in the middle of the list, so it
  /// is merged by id (ids grow with creation order), not appended.
  void mergeWindow(List<PublicChatMessage> window) {
    if (window.isEmpty) return;
    final existingIds = _messages.map((m) => m.id).toSet();
    final fresh = window.where((m) => !existingIds.contains(m.id)).toList();
    if (fresh.isEmpty) return;
    _messages.addAll(fresh);
    _messages.sort((a, b) {
      final ai = int.tryParse(a.id);
      final bi = int.tryParse(b.id);
      if (ai != null && bi != null) return ai.compareTo(bi);
      return a.createdAt.compareTo(b.createdAt);
    });
    _emit();
  }

  /// Adds older messages (from pagination) at the start of the list.
  void prependHistory(List<PublicChatMessage> older) {
    final existingIds = _messages.map((m) => m.id).toSet();
    final fresh = older.where((m) => !existingIds.contains(m.id)).toList();
    if (fresh.isEmpty) return;
    _messages.insertAll(0, fresh);
    _emit();
  }

  void _addMessage(PublicChatMessage message) {
    if (_messages.any((m) => m.id == message.id)) return;
    _messages.add(message);
    _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _emit();
  }

  void _updateMessage(PublicChatMessage message) {
    final index = _messages.indexWhere((m) => m.id == message.id);
    if (index == -1) {
      _addMessage(message);
      return;
    }
    _messages[index] = message;
    _emit();
  }

  void _removeMessage(String id) {
    final before = _messages.length;
    _messages.removeWhere((m) => m.id == id);
    if (_messages.length != before) _emit();
  }

  void _emit() {
    if (!_messagesController.isClosed) {
      _messagesController.add(List.unmodifiable(_messages));
    }
  }

  Future<void> disconnect() async {
    _connected = false;
    await _wsSubscription?.cancel();
    _wsSubscription = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  Future<void> dispose() async {
    await disconnect();
    await _messagesController.close();
    await _isOwnerController.close();
    await _isBlockedController.close();
  }
}
