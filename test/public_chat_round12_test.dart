// Round 12 widget tests for the public chat (TDD: written before the
// implementation). The screen takes an injectable [PublicChatService] and a
// [currentUserId] so tests never touch Firebase Auth / Firestore.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:recovery_app/screens/public_chat_screen.dart';
import 'package:recovery_app/services/language_service.dart';
import 'package:recovery_app/services/public_chat_service.dart';
import 'package:recovery_app/widgets/user_avatar.dart';

/// 1x1 transparent PNG served for every avatar image request in tests.
const _transparentPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

class _MockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  bool _autoUncompress = true;

  @override
  bool get autoUncompress => _autoUncompress;

  @override
  set autoUncompress(bool value) => _autoUncompress = value;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    // Google Fonts requests fail gracefully (fallback font) instead of
    // receiving fake PNG bytes that cannot be parsed as a font.
    if (url.host.contains('gstatic') || url.host.contains('googleapis')) {
      return _MockHttpRequest(404, const <int>[]);
    }
    return _MockHttpRequest(200, _transparentPng);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpRequest implements HttpClientRequest {
  _MockHttpRequest(this._statusCode, this._body);

  final int _statusCode;
  final List<int> _body;

  @override
  Future<HttpClientResponse> close() async =>
      _MockHttpResponse(_statusCode, _body);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpResponse implements HttpClientResponse {
  _MockHttpResponse(this._statusCode, this._body);

  final int _statusCode;
  final List<int> _body;

  @override
  int get statusCode => _statusCode;

  @override
  int get contentLength => _body.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_body).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fake chat service: drives the screen without network or Firebase.
class _FakePublicChatService extends PublicChatService {
  _FakePublicChatService({bool isOwner = false, bool isBlocked = false})
      : _fakeIsOwner = isOwner,
        _fakeIsBlocked = isBlocked;

  final _messagesController = StreamController<List<PublicChatMessage>>.broadcast();
  final _ownersController = StreamController<bool>.broadcast();
  final _blockedController = StreamController<bool>.broadcast();

  final bool _fakeIsOwner;
  final bool _fakeIsBlocked;

  List<PublicChatMessage> _current = [];
  final List<String> blockedUserIds = [];

  @override
  Stream<List<PublicChatMessage>> get messagesStream =>
      _messagesController.stream;

  @override
  Stream<bool> get isOwnerStream => _ownersController.stream;

  @override
  Stream<bool> get isBlockedStream => _blockedController.stream;

  @override
  bool get isOwner => _fakeIsOwner;

  @override
  bool get isBlocked => _fakeIsBlocked;

  @override
  bool get isConnected => true;

  void emitMessages(List<PublicChatMessage> messages) {
    _current = messages;
    _messagesController.add(List.unmodifiable(messages));
  }

  @override
  Future<void> fetchMe() async {}

  @override
  Future<void> connect() async {
    emitMessages(_current);
  }

  @override
  Future<List<PublicChatMessage>> fetchHistory({
    String? before,
    int limit = 50,
  }) async =>
      _current;

  @override
  Future<void> blockUser(String userId) async {
    blockedUserIds.add(userId);
  }

  @override
  Future<void> dispose() async {
    await _messagesController.close();
    await _ownersController.close();
    await _blockedController.close();
    await super.dispose();
  }
}

PublicChatMessage _msg({
  required String id,
  required String userId,
  required String name,
  required String text,
}) {
  return PublicChatMessage(
    id: id,
    userId: userId,
    userName: name,
    userPhotoUrl: 'https://example.com/$userId.png',
    text: text,
    createdAt: DateTime(2026, 12, 3, 10, 0),
  );
}

List<PublicChatMessage> _twoMessages() => [
      _msg(id: '1', userId: 'user-ali', name: 'Ali', text: 'Hello from Ali'),
      _msg(id: '2', userId: 'me', name: 'Me', text: 'Hello from me'),
    ];

Future<void> _pumpChat(
  WidgetTester tester,
  _FakePublicChatService service,
  List<PublicChatMessage> messages,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider<LanguageService>(
        create: (_) => LanguageService(),
        child: PublicChatScreen(chatService: service, currentUserId: 'me'),
      ),
    ),
  );
  await tester.pump();
  service.emitMessages(messages);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    HttpOverrides.global = _MockHttpOverrides();
  });
  tearDown(() {
    HttpOverrides.global = null;
  });

  testWidgets('round 12: men-only header is shown at the top',
      (tester) async {
    final service = _FakePublicChatService();
    await _pumpChat(tester, service, []);
    expect(find.text('فقط للرجال'), findsOneWidget);
  });

  testWidgets('round 12: sender name and avatar are shown per message',
      (tester) async {
    final service = _FakePublicChatService();
    await _pumpChat(tester, service, _twoMessages());
    // Other user: name label + avatar.
    expect(find.text('Ali'), findsOneWidget);
    expect(find.byType(UserAvatar), findsOneWidget);
    // Own message: sender label too (localized "You" in default Arabic).
    expect(find.text('أنت'), findsOneWidget);
    // Both message texts are visible.
    expect(find.text('Hello from Ali'), findsOneWidget);
    expect(find.text('Hello from me'), findsOneWidget);
  });

  testWidgets('round 12: admin can block another user from their message',
      (tester) async {
    final service = _FakePublicChatService(isOwner: true);
    await _pumpChat(tester, service, _twoMessages());

    await tester.longPress(find.text('Hello from Ali'));
    await tester.pumpAndSettle();
    expect(find.text('حظر المستخدم'), findsOneWidget);

    // Tapping the sheet item opens the confirm dialog; confirm it.
    await tester.tap(find.text('حظر المستخدم').last);
    await tester.pumpAndSettle();
    // Dialog title + confirm button.
    expect(find.text('حظر المستخدم'), findsNWidgets(2));
    await tester.tap(find.text('حظر المستخدم').last);
    await tester.pumpAndSettle();
    expect(service.blockedUserIds, ['user-ali']);
    expect(find.text('تم حظر المستخدم'), findsOneWidget);
  });

  testWidgets('round 12: non-admin never sees the block action',
      (tester) async {
    final service = _FakePublicChatService(isOwner: false);
    await _pumpChat(tester, service, _twoMessages());

    await tester.longPress(find.text('Hello from Ali'));
    await tester.pumpAndSettle();
    expect(find.text('حظر المستخدم'), findsNothing);
  });

  testWidgets('round 12: admin never sees block on their own message',
      (tester) async {
    final service = _FakePublicChatService(isOwner: true);
    await _pumpChat(tester, service, _twoMessages());

    await tester.longPress(find.text('Hello from me'));
    await tester.pumpAndSettle();
    expect(find.text('حظر المستخدم'), findsNothing);
  });

  testWidgets('round 12: blocked user sees a notice and cannot type',
      (tester) async {
    final service = _FakePublicChatService(isBlocked: true);
    await _pumpChat(tester, service, _twoMessages());

    expect(find.textContaining('تم حظرك'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.enabled, isFalse);
  });
}
