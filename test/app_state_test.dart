import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ypt_client/app_state.dart';
import 'package:ypt_client/desktop_shell.dart';
import 'package:ypt_client/models.dart';
import 'package:ypt_client/screens/create_group_screen.dart';
import 'package:ypt_client/screens/group_chat_screen.dart';
import 'package:ypt_client/screens/group_room_screen.dart';
import 'package:ypt_client/screens/groups_view.dart';
import 'package:ypt_client/screens/home_screen.dart';
import 'package:ypt_client/screens/login_screen.dart';
import 'package:ypt_client/screens/member_detail_screen.dart';
import 'package:ypt_client/screens/signup_screen.dart';
import 'package:ypt_client/screens/timer_view.dart';
import 'package:ypt_client/ypt_api.dart';

class _RecordingDesktopShell extends DesktopShellBridge {
  final List<Map<String, String>> shownNotifications = [];
  bool trayEnabled = true;
  bool startupEnabled = false;

  _RecordingDesktopShell() : super(supportedOverride: true);

  @override
  Future<DesktopShellSettings> getSettings() async => DesktopShellSettings(
        backgroundTray: trayEnabled,
        launchAtStartup: startupEnabled,
      );

  @override
  Future<bool> setBackgroundTray(bool enabled) async {
    trayEnabled = enabled;
    return enabled;
  }

  @override
  Future<bool> setLaunchAtStartup(bool enabled) async {
    startupEnabled = enabled;
    return enabled;
  }

  @override
  Future<void> updateTrayLabels({
    required String tooltip,
    required String showLabel,
    required String quitLabel,
  }) async {}

  @override
  Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    shownNotifications.add({'title': title, 'body': body});
  }
}

http.Response utf8Json(Object payload, [int status = 200]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(payload)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

String _fakeJwt(int userId) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final payload = base64Url.encode(utf8.encode('{"user_id":$userId}'));
  return '$header.$payload.sig';
}

Map<String, dynamic> _reloadInfoJson({int studyMs = 1000}) => {
      's': true,
      'n': 'Tester',
      'ct': 'YKS',
      'ci': 1,
      'coid': 90,
      'ss': [
        {'id': 10, 'tt': 'TYT Matematik', 'sm': studyMs, 'or': 0, 'co': 0xFFE8552D}
      ],
      'dl': {'sm': studyMs, 'rm': 0, 'mm': studyMs, 'ad': 0, 'dt': AppState.todayStr()},
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('stopTimer freezes immediately, prevents double-tap, and distinguishes local vs server timing', () async {
    var stopCalls = 0;
    final stopCompleter = Completer<http.Response>();

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/study/start') {
        return http.Response(
          jsonEncode({
            's': true,
            'dl': {'sm': 1000, 'rm': 0, 'mm': 1000, 'ad': 0, 'dt': AppState.todayStr()},
          }),
          200,
        );
      }
      if (path == '/study/stop') {
        stopCalls++;
        return stopCompleter.future;
      }
      if (path == '/user/v2/reload/info') {
        return http.Response(jsonEncode(_reloadInfoJson(studyMs: 6000)), 200);
      }
      if (path == '/logs/day') {
        return http.Response(jsonEncode({'s': true, 'dl': {'ls': []}}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client));
    state.api.jwt = _fakeJwt(42);
    state.user = UserData.fromJson(_reloadInfoJson(studyMs: 1000));

    await state.startTimer(state.user!.subjects.first);
    expect(state.studying, isTrue);

    final firstStop = state.stopTimer();
    // Synchronous freeze before awaiting SharedPreferences/HTTP.
    expect(state.timerLoading, isTrue);
    expect(state.stopPending, isTrue);
    expect(state.stopPhase, StopPhase.savingLocal);

    // Second concurrent tap must not trigger a second POST /study/stop.
    final secondStop = state.stopTimer();

    stopCompleter.complete(
      http.Response(
        jsonEncode({
          's': true,
          'dl': {'sm': 6000, 'rm': 0, 'mm': 6000, 'ad': 0, 'dt': AppState.todayStr()},
        }),
        200,
      ),
    );
    await Future.wait([firstStop, secondStop]);

    expect(stopCalls, 1);
    expect(state.studying, isFalse);
    expect(state.stopPending, isFalse);
    expect(state.timerLoading, isFalse);
    expect(state.stopPhase, StopPhase.confirmed);
    expect(state.lastStopLocalMs, isNotNull);
    expect(state.lastStopServerMs, isNotNull);
    expect(state.user?.dayLog?.studyMs, 6000);
  });

  test('failed stopTimer preserves elapsed time, restores on reopen, and clears on server check', () async {
    final jwt = _fakeJwt(77);
    SharedPreferences.setMockInitialValues({'jwt': jwt});

    final failingClient = MockClient((request) async {
      final path = request.url.path;
      if (path == '/study/start') {
        return http.Response(
          jsonEncode({
            's': true,
            'dl': {'sm': 1000, 'rm': 0, 'mm': 1000, 'ad': 0, 'dt': AppState.todayStr()},
          }),
          200,
        );
      }
      if (path == '/study/stop') {
        return http.Response('error', 500);
      }
      if (path == '/user/v2/reload/info') {
        return http.Response(jsonEncode(_reloadInfoJson(studyMs: 1000)), 200);
      }
      if (path == '/logs/day') {
        return http.Response(jsonEncode({'s': true, 'dl': {'ls': []}}), 200);
      }
      return http.Response('{}', 404);
    });

    final state1 = AppState(
      api: YptApi(client: failingClient),
      enableBadgePolling: false,
    );
    await state1.tryAutoLogin();
    await state1.startTimer(state1.user!.subjects.first);
    await state1.stopTimer();

    expect(state1.stopPending, isTrue);
    expect(state1.studying, isTrue);
    expect(state1.stopPhase, StopPhase.unconfirmed);
    expect(state1.timerErrorText, contains('HTTP 500'));

    // Reopen with a new AppState instance: pending stop must be restored consistently.
    final state2 = AppState(
      api: YptApi(client: failingClient),
      enableBadgePolling: false,
    );
    await state2.tryAutoLogin();
    expect(state2.stopPending, isTrue);
    expect(state2.studying, isTrue);
    expect(state2.activeSubject?.id, 10);

    // User can verify with server and clear local pending state so they are never trapped.
    await state2.checkServerAndClearPendingStop();
    expect(state2.stopPending, isFalse);
    expect(state2.studying, isFalse);
    expect(state2.stopPhase, StopPhase.idle);
  });

  test('loadGroups handles section errors independently and joinGroup requires verification', () async {
    var myGroupsResponses = <List<Map<String, dynamic>>>[
      [], // initial loadGroups -> empty
      [], // post-join verification -> still empty -> must fail!
    ];
    var joinCalled = 0;

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/group/groups/v2') {
        if (myGroupsResponses.isEmpty) {
          return http.Response('err', 500);
        }
        final list = myGroupsResponses.removeAt(0);
        return http.Response(jsonEncode({'s': true, 'gs': list}), 200);
      }
      if (path == '/group/list-new-2') {
        return http.Response(
          jsonEncode({
            's': true,
            'gs': [
              {'id': 501, 't': 'YKS 2026', 'c': 'YKS', 'on': 'Admin', 'sn': 'Hedef', 'mc': 12}
            ],
          }),
          200,
        );
      }
      if (path == '/group/join/v2') {
        joinCalled++;
        return http.Response(jsonEncode({'s': true}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client));
    state.api.jwt = _fakeJwt(99);
    state.user = UserData.fromJson(_reloadInfoJson());

    await state.loadGroups();
    expect(state.groups.length, 1);
    expect(state.joinedGroups, isEmpty);
    expect(state.groupSectionErrors, isEmpty);

    // Even if /group/join/v2 returns {s: true}, if myGroups doesn't contain the group, throw!
    await expectLater(state.joinGroup(501), throwsA(isA<StateError>()));
    expect(joinCalled, 1);

    // Independent section error when myGroups fails on next loadGroups:
    await state.loadGroups();
    expect(state.groupSectionErrors.containsKey('my_groups'), isTrue);
    expect(state.groupSectionErrors.containsKey('browse_groups'), isFalse);
    expect(state.groups.length, 1);
  });

  testWidgets('GroupRoomScreen opens MemberDetailScreen and loads weekly/monthly/history stats', (tester) async {
    Map<String, dynamic>? rangeBody;
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/logs/group/members/v2') {
        return http.Response(
          jsonEncode({
            's': true,
            'ms': [
              {
                'ud': 17654872,
                'gd': 45487366,
                'n': 'Eda Santiago',
                'ct': 'YKS',
                'dl': {'dt': '2026-12-24', 'sm': 5400000, 'is': false},
              }
            ],
          }),
          200,
        );
      }
      if (path == '/logs/group/member/dialog/v3') {
        return http.Response(
          jsonEncode({
            's': true,
            'm': 'TYT/AYT hedef!',
            'dl': {'sm': 5400000, 'mm': 3600000, 'dt': '2026-12-24'},
          }),
          200,
        );
      }
      if (path == '/logs/range/days') {
        rangeBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            's': true,
            'ls': [
              {'dt': '2026-12-02', 'sm': 7200000, 'mm': 3600000, 'ls': []},
              {'dt': '2026-12-22', 'sm': 3600000, 'mm': 1800000, 'ls': []},
              {'dt': '2026-12-24', 'sm': 5400000, 'mm': 3600000, 'ls': []},
            ],
            'ss': [],
          }),
          200,
        );
      }
      if (path == '/logs/day') {
        return http.Response(
          jsonEncode({
            's': true,
            'dl': {'dt': '2026-12-24', 'sm': 5400000, 'ls': []},
            'ss': [],
            'sbs': [],
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(99);
    state.user = UserData.fromJson(_reloadInfoJson());
    await state.setLanguage('tr');

    final group = Group(
      id: 7711498,
      title: 'Vatan Sağolsun',
      category: 'YKS',
      owner: 'Owner',
      slogan: 'Test',
      memberCount: 1,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: GroupRoomScreen(group: group, joined: true)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Eda Santiago'), findsOneWidget);
    await tester.tap(find.text('Eda Santiago'));
    await tester.pumpAndSettle();

    expect(find.byType(MemberDetailScreen), findsOneWidget);
    expect(rangeBody?['endDate'], '2026-12-25');
    expect(find.text('TYT/AYT hedef!'), findsOneWidget);
    expect(find.text('Günlük Çalışma Süresi · 2026-12-24'), findsOneWidget);
    expect(find.text('01:30:00'), findsWidgets);
    expect(find.text('Haftalık Çalışma Süresi'), findsOneWidget);
    expect(find.text('02:30:00'), findsOneWidget); // Dec 22 (1h) + Dec 24 (1.5h)
    expect(find.text('Aylık Çalışma Süresi'), findsOneWidget);
    expect(find.text('04:30:00'), findsOneWidget); // Dec 2 (2h) + Dec 22 (1h) + Dec 24 (1.5h)
    expect(find.text('TYT / AYT Ders Dağılımı'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('2026-12-02'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Önceki Günlerin Geçmişi · 2026-12'), findsOneWidget);
    expect(find.text('2026-12-22'), findsOneWidget);
    expect(find.text('2026-12-02'), findsOneWidget);
  });

  testWidgets('TimerView renders retry, clear button, and timing metrics when stopPending', (tester) async {
    final state = AppState(api: YptApi(client: MockClient((_) async => http.Response('{}', 500))));
    state.api.jwt = _fakeJwt(11);
    state.user = UserData.fromJson(_reloadInfoJson());
    await state.setLanguage('tr');
    state.activeSubject = state.user!.subjects.first;
    state.elapsed = const Duration(seconds: 15);
    state.stopPending = true;
    state.stopTimedOut = true;
    state.timerErrorText = 'request timed out';
    state.lastStopLocalMs = 2;
    state.lastStopServerMs = 15001;

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: TimerView())),
      ),
    );

    expect(find.text('Kaydetmeyi tekrar dene'), findsOneWidget);
    expect(find.text('Sunucuyu kontrol et ve temizle'), findsOneWidget);
    expect(find.text('Yerel işlem: 2 ms · Sunucu bekleme: 15001 ms'), findsOneWidget);
  });

  test('searchGroups, joinGroup, leaveGroup, nudgeGroupMember, and chat badges use verified payloads', () async {
    Map<String, dynamic>? searchBody;
    Map<String, dynamic>? joinBody;
    Map<String, dynamic>? leaveBody;
    Map<String, dynamic>? chatLeaveBody;
    Map<String, dynamic>? nudgeBody;
    var joined = false;
    var nudgeSuccess = true;

    final client = MockClient((request) async {
      final path = request.url.path;
      final body = request.body.isEmpty
          ? null
          : jsonDecode(request.body) as Map<String, dynamic>;
      if (path == '/group/list/search-2') {
        searchBody = body;
        return http.Response(
          jsonEncode({
            's': true,
            'gs': [
              {
                'id': 8148941,
                't': 'yks ilk 3 divalar',
                'c': 'YKS',
                'on': 'ceronibo',
                'sn': 'azim',
                'mc': 10,
                'jc': 2,
                'hp': false,
              }
            ],
          }),
          200,
        );
      }
      if (path == '/group/join/v2') {
        joinBody = body;
        joined = true;
        return http.Response(jsonEncode({'s': true}), 200);
      }
      if (path == '/group/leave') {
        leaveBody = body;
        joined = false;
        return http.Response(jsonEncode({'s': true}), 200);
      }
      if (path == '/chat/group/leave') {
        chatLeaveBody = body;
        return http.Response(jsonEncode({'s': true}), 200);
      }
      if (path == '/group/groups/v2') {
        return http.Response(
          jsonEncode({
            's': true,
            'gs': joined
                ? [
                    {
                      'id': 8148941,
                      't': 'yks ilk 3 divalar',
                      'c': 'YKS',
                      'on': 'ceronibo',
                      'sn': 'azim',
                      'mc': 10,
                      'jc': 3,
                    }
                  ]
                : [],
          }),
          200,
        );
      }
      if (path == '/group/list-new-2') {
        return http.Response(jsonEncode({'s': true, 'gs': []}), 200);
      }
      if (path == '/group/groups/chat-badges') {
        return http.Response(
          jsonEncode({
            's': true,
            'badges': [
              {'groupId': 8148941, 'unreadCount': 3},
            ],
          }),
          200,
        );
      }
      if (path == '/group/push/shake') {
        nudgeBody = body;
        return http.Response(jsonEncode({'s': nudgeSuccess}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(
      api: YptApi(client: client),
      enableBadgePolling: false,
    );
    state.api.jwt = _fakeJwt(18891066);
    state.user = UserData.fromJson({
      ..._reloadInfoJson(),
      'n': 'OGUZ Vİ BRİTANNİA',
    });

    await state.searchGroups('yks');
    expect(searchBody, {'search': 'yks', 'page': 1, 'p': true});
    expect(state.searchResults.single.id, 8148941);
    expect(state.searchResults.single.joinedCount, 2);

    await state.joinGroup(8148941);
    expect(joinBody, {
      'id': 8148941,
      'release': true,
      'canCam': true,
      'studiconID': null,
      'nickname': 'OGUZ Vİ BRİTANNİA',
      'p': true,
      'profileId': 'account',
    });
    expect(state.joinedGroups.any((g) => g.id == 8148941), isTrue);
    expect(state.totalUnreadGroupMessages, 3);
    expect(state.unreadCountForGroup(8148941), 3);

    await state.nudgeGroupMember(8148941, 17654872);
    expect(nudgeBody, {
      'user_id': 17654872,
      'group_id': 8148941,
      'from': 'OGUZ Vİ BRİTANNİA',
    });

    nudgeSuccess = false;
    await expectLater(
      state.nudgeGroupMember(8148941, 17654872),
      throwsA(isA<YptApiException>()),
    );

    await state.leaveGroup(8148941);
    expect(leaveBody, {'id': 8148941});
    expect(chatLeaveBody, {'group_id': 8148941});
    expect(state.joinedGroups, isEmpty);
  });

  testWidgets('GroupRoomScreen shows leave button next to chat button and confirms leave', (tester) async {
    var leftGroup = false;
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/logs/group/members/v2') {
        return http.Response(jsonEncode({'s': true, 'ms': []}), 200);
      }
      if (path == '/group/leave') {
        leftGroup = true;
        return http.Response(jsonEncode({'s': true}), 200);
      }
      if (path == '/chat/group/leave') {
        return http.Response(jsonEncode({'s': true}), 200);
      }
      if (path == '/group/groups/v2') {
        return http.Response(jsonEncode({'s': true, 'gs': []}), 200);
      }
      if (path == '/group/list-new-2') {
        return http.Response(jsonEncode({'s': true, 'gs': []}), 200);
      }
      if (path == '/group/groups/chat-badges') {
        return http.Response(jsonEncode({'s': true, 'badges': []}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(99);
    state.user = UserData.fromJson(_reloadInfoJson());
    await state.setLanguage('tr');
    final group = Group(
      id: 777,
      title: 'sAy27',
      category: 'YKS',
      owner: 'Owner',
      slogan: 'SAY27',
      memberCount: 35,
    );
    state.joinedGroups = [group];

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: GroupRoomScreen(group: group, joined: true)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Grup sohbeti'), findsOneWidget);
    expect(find.byTooltip('Gruptan ayrıl'), findsOneWidget);

    await tester.tap(find.byTooltip('Gruptan ayrıl'));
    await tester.pumpAndSettle();
    expect(find.text('Bu gruptan ayrılmak istediğine emin misin?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Gruptan ayrıl'));
    await tester.pumpAndSettle();
    expect(leftGroup, isTrue);
  });

  testWidgets('GroupChatScreen keeps existing messages visible without full-screen spinner after send', (tester) async {
    final messages = <Map<String, dynamic>>[
      {'did': 'm1', 'nn': 'Ali', 'uid': 2, 'msg': 'Merhaba', 'ts': 1700000000},
    ];
    final refreshCompleter = Completer<http.Response>();
    var fetchCount = 0;

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/chat/group/messages') {
        fetchCount++;
        if (fetchCount == 1) {
          return http.Response(jsonEncode({'s': true, 'm': messages}), 200);
        }
        return refreshCompleter.future;
      }
      if (path == '/chat/group/message') {
        messages.add({'did': 'm2', 'nn': 'Tester', 'uid': 99, 'msg': 'Selam', 'ts': 1700000010});
        return http.Response(jsonEncode({'s': true}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(99);
    state.user = UserData.fromJson(_reloadInfoJson());
    final group = Group(
      id: 777,
      title: 'sAy27',
      category: 'YKS',
      owner: 'Owner',
      slogan: 'SAY27',
      memberCount: 35,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: GroupChatScreen(group: group)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Merhaba'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Selam');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.pump();

    // While the background refresh is still in flight, the existing message stays visible (no full-screen reload!).
    expect(find.text('Merhaba'), findsOneWidget);

    refreshCompleter.complete(
      http.Response(jsonEncode({'s': true, 'm': messages}), 200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Selam'), findsOneWidget);
  });

  test('loadStats uses dayLog study date and falls back to yesterday when today is empty', () async {
    final requestedRankDates = <String>[];
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    String two(int n) => n.toString().padLeft(2, '0');
    final yesterdayStr =
        '${yesterday.year}-${two(yesterday.month)}-${two(yesterday.day)}';

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/user/v2/reload/info') {
        return http.Response(
          jsonEncode({
            's': true,
            'n': 'Tester',
            'ct': 'YKS',
            'ci': 194,
            'coid': 22,
            'ss': [],
            'dl': {'sm': 1000, 'rm': 0, 'mm': 1000, 'ad': 0, 'dt': yesterdayStr},
          }),
          200,
        );
      }
      if (path == '/logs/day') {
        return http.Response(jsonEncode({'s': true, 'dl': {'ls': []}}), 200);
      }
      if (path == '/logs/my-category-rank') {
        return http.Response(jsonEncode({'s': true, 'mr': 12}), 200);
      }
      if (path == '/logs/category/member/ranks') {
        final date = request.url.queryParameters['date'] ?? '';
        requestedRankDates.add(date);
        return http.Response(
          jsonEncode({
            's': true,
            'ms': date == yesterdayStr
                ? [
                    {
                      'ud': 17074142,
                      'n': 'betoli',
                      'ct': 'YKS',
                      'sd': -1,
                      'si': 0,
                      'dl': {'sm': 0, 'is': false},
                    }
                  ]
                : [],
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(18891066);
    state.user = UserData.fromJson(_reloadInfoJson());

    await state.loadStats();

    expect(requestedRankDates, [yesterdayStr]);
    expect(state.activeStatsDate, yesterdayStr);
    expect(state.myRank, 12);
    expect(state.ranks.length, 1);
    expect(state.ranks.first.nickname, 'betoli');
    expect(state.ranks.first.studyMs, 0);
  });

  testWidgets('GroupChatScreen keeps text field focused after pressing Enter to send', (tester) async {
    final messages = <Map<String, dynamic>>[];

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/chat/group/messages') {
        return http.Response(jsonEncode({'s': true, 'm': messages}), 200);
      }
      if (path == '/chat/group/message') {
        messages.add({'did': 'm1', 'nn': 'Tester', 'uid': 99, 'msg': 'Test1', 'ts': 1700000010});
        return http.Response(jsonEncode({'s': true}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(99);
    state.user = UserData.fromJson(_reloadInfoJson());
    final group = Group(
      id: 777,
      title: 'sAy27',
      category: 'YKS',
      owner: 'Owner',
      slogan: 'SAY27',
      memberCount: 35,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: GroupChatScreen(group: group)),
      ),
    );
    await tester.pumpAndSettle();

    // Focused immediately on opening GroupChatScreen without clicking.
    final initialEditable =
        tester.widget<EditableText>(find.byType(EditableText));
    expect(initialEditable.focusNode.hasFocus, isTrue);

    final fieldFinder = find.byType(TextField);
    await tester.enterText(fieldFinder, 'Test1');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    expect(find.text('Test1'), findsOneWidget);
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
  });

  test('loadGroups keeps browseGroups results when loadStats replaces UserData concurrently', () async {
    final browseCompleter = Completer<http.Response>();

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/user/v2/reload/info') {
        return http.Response(jsonEncode(_reloadInfoJson()), 200);
      }
      if (path == '/logs/day') {
        return http.Response(jsonEncode({'s': true, 'dl': {'ls': []}}), 200);
      }
      if (path == '/logs/my-category-rank') {
        return http.Response(jsonEncode({'s': true, 'mr': 5}), 200);
      }
      if (path == '/logs/category/member/ranks') {
        return http.Response(jsonEncode({'s': true, 'ms': []}), 200);
      }
      if (path == '/group/groups/v2') {
        return http.Response(
          jsonEncode({
            's': true,
            'gs': [
              {'id': 1, 't': 'My Group', 'c': 'YKS', 'on': 'Me', 'sn': '', 'mc': 50}
            ],
          }),
          200,
        );
      }
      if (path == '/group/list-new-2') {
        return browseCompleter.future;
      }
      if (path == '/group/groups/chat-badges') {
        return http.Response(jsonEncode({'s': true, 'badges': []}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(18891066);
    state.user = UserData.fromJson(_reloadInfoJson());

    // Start loadGroups() and loadStats() concurrently as HomeScreen does on launch.
    final groupsFuture = state.loadGroups();
    await state.loadStats();

    // Even after loadStats replaced state.user, browseGroups must still populate state.groups.
    browseCompleter.complete(
      http.Response(
        jsonEncode({
          's': true,
          'gs': [
            {'id': 200, 't': 'Browse Group', 'c': 'YKS', 'on': 'Owner', 'sn': '', 'mc': 20}
          ],
        }),
        200,
      ),
    );
    await groupsFuture;

    expect(state.joinedGroups.length, 1);
    expect(state.groups.length, 1);
    expect(state.groups.first.title, 'Browse Group');
  });

  testWidgets('password-protected group opens password dialog, verifies check-password, blocks ua:true, and joins with password', (tester) async {
    Map<String, dynamic>? checkPwBody;
    Map<String, dynamic>? joinBody;
    var joined = false;
    var usesApplication = false;

    http.Response utf8Json(Object payload, [int status = 200]) =>
        http.Response.bytes(
          utf8.encode(jsonEncode(payload)),
          status,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );

    final client = MockClient((request) async {
      final path = request.url.path;
      final body = request.body.isEmpty
          ? null
          : jsonDecode(request.body) as Map<String, dynamic>;
      if (path == '/group/groups/v2') {
        return utf8Json({
          's': true,
          'gs': joined
              ? [
                  {
                    'id': 8153236,
                    't': 'OGUZBABA56',
                    'c': 'YKS',
                    'on': 'OGUZ',
                    'sn': 'KRALLAR GELSİN',
                    'mc': 11,
                    'jc': 2,
                    'hp': true,
                  }
                ]
              : [],
        });
      }
      if (path == '/group/list-new-2') {
        return utf8Json({
          's': true,
          'gs': [
            {
              'id': 8153236,
              't': 'OGUZBABA56',
              'c': 'YKS',
              'on': 'OGUZ',
              'sn': 'KRALLAR GELSİN',
              'mc': 11,
              'jc': 1,
              'hp': true,
            }
          ],
        });
      }
      if (path == '/group/groups/chat-badges') {
        return utf8Json({'s': true, 'badges': []});
      }
      if (path == '/group/check-password') {
        checkPwBody = body;
        final ok = body?['password'] == '12345';
        return utf8Json(ok ? {'s': true} : {'s': false, 'c': '104'});
      }
      if (path == '/group/search-info/v2') {
        return utf8Json(
          {'s': true, 'nt': 'KRALLAR GELSİN', 'ua': usesApplication},
        );
      }
      if (path == '/group/join/v2') {
        joinBody = body;
        joined = true;
        return utf8Json({'s': true});
      }
      return utf8Json({}, 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(19423765);
    state.user = UserData.fromJson({..._reloadInfoJson(), 'n': 'NABERSINIZ'});
    await state.setLanguage('tr');
    expect(usesApplication, isFalse);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: GroupsView())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OGUZBABA56'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Katıl'));
    await tester.pumpAndSettle();

    expect(find.text('Grup şifresini gir'), findsOneWidget);

    // Wrong password stays in dialog and shows error without calling join/v2.
    await tester.enterText(find.byType(TextField).last, '00000');
    await tester.tap(find.widgetWithText(FilledButton, 'Katıl'));
    await tester.pumpAndSettle();
    expect(find.text('Grup şifresi hatalı.'), findsOneWidget);
    expect(joinBody, isNull);

    // Correct password succeeds through /group/check-password -> /group/join/v2.
    await tester.enterText(find.byType(TextField).last, '12345');
    await tester.tap(find.widgetWithText(FilledButton, 'Katıl'));
    await tester.pumpAndSettle();

    expect(checkPwBody, {'id': 8153236, 'password': '12345'});
    expect(joinBody, {
      'id': 8153236,
      'release': true,
      'canCam': true,
      'studiconID': null,
      'nickname': 'NABERSINIZ',
      'p': true,
      'profileId': 'account',
      'password': '12345',
    });
    expect(state.joinedGroups.any((g) => g.id == 8153236), isTrue);
  });

  test('GET /user/notifications and chat-badges trigger deduplicated desktop notifications', () async {
    var badgeUnread = 2;
    var notificationsPayload = <Map<String, dynamic>>[
      {'id': 'n1', 'tt': 'Grup Onayı', 'm': 'Gruba katılımın onaylandı', 'ca': '2026-12-25'},
    ];

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/user/notifications') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'s': true, 'ns': notificationsPayload})),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (path == '/group/groups/chat-badges') {
        return http.Response(
          jsonEncode({
            's': true,
            'badges': [
              {'groupId': 8153236, 'unreadCount': badgeUnread},
            ],
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final shell = _RecordingDesktopShell();
    final state = AppState(
      api: YptApi(client: client),
      desktopShell: shell,
      enableBadgePolling: false,
    );
    state.api.jwt = _fakeJwt(19423765);
    state.user = UserData.fromJson(_reloadInfoJson());
    await state.setLanguage('tr');
    state.joinedGroups = [
      Group(
        id: 8153236,
        title: 'OGUZBABA56',
        category: 'YKS',
        owner: 'OGUZ',
        slogan: '',
        memberCount: 11,
      ),
    ];

    await state.refreshNotifications();
    expect(state.notifications.length, 1);
    expect(state.unreadNotificationCount, 1);
    expect(shell.shownNotifications.length, 1);
    expect(shell.shownNotifications.last['title'], 'Grup Onayı');
    expect(shell.shownNotifications.last['body'], 'Gruba katılımın onaylandı');

    // Polling again with the same notification must NOT fire a duplicate desktop alert.
    await state.refreshNotifications();
    expect(shell.shownNotifications.length, 1);

    await state.markAllNotificationsRead();
    expect(state.unreadNotificationCount, 0);

    // Chat badge increase (0 -> 2) triggers one desktop notification.
    await state.refreshGroupChatBadges();
    expect(shell.shownNotifications.length, 2);
    expect(shell.shownNotifications.last['body'], 'OGUZBABA56 (2)');

    // Same unread count (2) does NOT spam again.
    await state.refreshGroupChatBadges();
    expect(shell.shownNotifications.length, 2);

    // Higher unread count (2 -> 4) triggers a fresh desktop notification.
    badgeUnread = 4;
    await state.refreshGroupChatBadges();
    expect(shell.shownNotifications.length, 3);
    expect(shell.shownNotifications.last['body'], 'OGUZBABA56 (4)');
  });

  testWidgets('3-step SignupScreen verifies email code, password rules, 60-byte nickname, and Turkish category selection', (tester) async {
    expect(AppState.isValidYptPassword('short1A'), isFalse); // < 8 chars
    expect(AppState.isValidYptPassword('onlylowercase'), isFalse); // 1 category
    expect(AppState.isValidYptPassword('Ilove137'), isTrue); // 3 categories, >= 8
    expect(AppState.isValidYptPassword('abcdefgh!'), isTrue); // lowercase + special
    expect(AppState.utf8ByteLength('ŞĞÜİÖÇ'), 12); // 2 UTF-8 bytes per char

    Map<String, dynamic>? sendCodeBody;
    Map<String, dynamic>? verifyCodeBody;
    Map<String, dynamic>? createAccountBody;
    Map<String, dynamic>? nicknameBody;
    Map<String, dynamic>? selectCategoryBody;

    final client = MockClient((request) async {
      final path = request.url.path;
      final body = request.body.isEmpty
          ? null
          : jsonDecode(request.body) as Map<String, dynamic>;
      if (path == '/user/v2/send-signup-code') {
        sendCodeBody = body;
        return http.Response(jsonEncode({'s': true}), 200);
      }
      if (path == '/user/v2/verify-code') {
        verifyCodeBody = body;
        return http.Response(jsonEncode({'s': true}), 200);
      }
      if (path == '/user/v2/create-email-account') {
        createAccountBody = body;
        return http.Response(
          jsonEncode({
            's': true,
            'jwt': _fakeJwt(19423765),
            'n': '',
            'ct': '',
            'ci': 1,
            'coid': 1,
            'ss': [],
          }),
          200,
        );
      }
      if (path == '/user/nickname/change') {
        nicknameBody = body;
        return http.Response(jsonEncode({'s': true, 'pv': 1}), 200);
      }
      if (path == '/category/countries') {
        return http.Response(
          jsonEncode({
            's': true,
            'cs': [
              {'id': 22, 't': 'TURKEY', 'c': 'TR', 'tz': 'Europe/Istanbul'},
            ],
          }),
          200,
        );
      }
      if (path == '/category/category-by-country' && request.method == 'GET') {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              's': true,
              'cs': CategoryOption.verifiedTurkeyDefaults
                  .map((c) => {
                        'id': c.id,
                        'tt': c.title,
                        't': c.shortTitle,
                        'o': c.order,
                        'sc': c.section,
                      })
                  .toList(),
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (path == '/category/category-by-country' && request.method == 'POST') {
        selectCategoryBody = body;
        return http.Response(
          jsonEncode({
            's': true,
            'coid': 22,
            'cid': 773,
            'ct': 'KPSS',
            'cot': 'TURKEY',
          }),
          200,
        );
      }
      if (path == '/user/v2/reload/info') {
        return http.Response(
          jsonEncode({
            ..._reloadInfoJson(),
            'n': 'NABERSINIZ',
            'ct': 'KPSS',
            'ci': 773,
            'coid': 22,
          }),
          200,
        );
      }
      if (path == '/logs/day') {
        return http.Response(jsonEncode({'s': true, 'dl': {'ls': []}}), 200);
      }
      if (path == '/group/groups/chat-badges') {
        return http.Response(jsonEncode({'s': true, 'badges': []}), 200);
      }
      if (path == '/user/notifications') {
        return http.Response(jsonEncode({'s': true, 'ns': []}), 200);
      }
      return http.Response('{}', 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    await state.setLanguage('tr');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(builder: (_) => const SignupScreen()),
                ),
                child: const Text('Open Signup'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Signup'));
    await tester.pumpAndSettle();

    // Step 1: Sign up
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'quaoq454@gmail.com');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Kod gönder'));
    await tester.pumpAndSettle();
    expect(sendCodeBody, {'email': 'quaoq454@gmail.com', 'language': 'en'});

    await tester.enterText(fields.at(1), '460186');
    await tester.enterText(fields.at(2), 'Ilove137');
    await tester.enterText(fields.at(3), 'Ilove137');
    final continueBtn = find.widgetWithText(FilledButton, 'Devam et');
    await tester.ensureVisible(continueBtn);
    await tester.pumpAndSettle();
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();

    expect(verifyCodeBody, {'email': 'quaoq454@gmail.com', 'code': '460186'});
    expect(createAccountBody, {
      'email': 'quaoq454@gmail.com',
      'password': 'Ilove137',
      'code': '460186',
      'loginProvider': 'Email',
      'language': 'en',
      'version': 810138,
    });
    expect(state.onboardingInProgress, isTrue);
    expect(state.loggedIn, isFalse);

    // Step 2: Create nickname (with live 0/60 Bayt counter)
    expect(find.text('0/60 Bayt'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'NABERSINIZ');
    await tester.pump();
    expect(find.text('10/60 Bayt'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Tamam'));
    await tester.pumpAndSettle();

    expect(nicknameBody, {'nickname': 'NABERSINIZ'});

    // Step 3: Category selection with 24-hour warning and grouped options
    expect(find.text('24 saat boyunca tekrar değiştirilemez'), findsOneWidget);
    expect(find.text('Öğrenciler'), findsOneWidget);
    expect(find.text('Lise 9–12, mezun ve YKS'), findsOneWidget);
    expect(find.text('KPSS, ALES, DGS ve kamu sınavları'), findsOneWidget);

    await tester.ensureVisible(find.text('KPSS, ALES, DGS ve kamu sınavları'));
    await tester.tap(find.text('KPSS, ALES, DGS ve kamu sınavları'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Tamam'));
    await tester.tap(find.widgetWithText(FilledButton, 'Tamam'));
    await tester.pumpAndSettle();

    expect(selectCategoryBody, {'category_id': 773});
    expect(state.onboardingInProgress, isFalse);
    expect(state.loggedIn, isTrue);
    expect(state.user?.nickname, 'NABERSINIZ');
    expect(state.user?.category, 'KPSS');
  });

  testWidgets('LoginScreen shows CNT branding, disclaimer, forgot password and no SSO', (tester) async {
    final state = AppState(
      api: YptApi(client: MockClient((_) async => http.Response('{}', 404))),
      enableBadgePolling: false,
    );
    await state.setLanguage('tr');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CNT'), findsOneWidget);
    expect(find.text('Yeolpumta (YPT) üçüncü parti istemcisi'), findsOneWidget);
    expect(find.text('Şifremi unuttum?'), findsOneWidget);
    expect(find.text('Hesap oluştur'), findsOneWidget);
    expect(find.textContaining('Kakao'), findsNothing);
    expect(find.textContaining('Naver'), findsNothing);
    expect(find.text('veya'), findsNothing);
  });

  test('password reset uses verified endpoints and logs in with returned jwt', () async {
    final calls = <String, Map<String, dynamic>?>{};
    final newJwt = _fakeJwt(555);
    final client = MockClient((request) async {
      final path = request.url.path;
      final body = request.body.isEmpty
          ? null
          : jsonDecode(request.body) as Map<String, dynamic>;
      calls[path] = body;
      if (path == '/user/v2/send-password-reset-code' ||
          path == '/user/v2/verify-code') {
        return utf8Json({'s': true});
      }
      if (path == '/user/v2/reset-password') {
        return utf8Json({..._reloadInfoJson(), 'jwt': newJwt});
      }
      if (path == '/user/v2/reload/info') return utf8Json(_reloadInfoJson());
      if (path == '/logs/day') return utf8Json({'s': true, 'dl': {'ls': []}});
      if (path == '/group/groups/chat-badges') {
        return utf8Json({'s': true, 'badges': []});
      }
      if (path == '/user/notifications') return utf8Json({'s': true, 'ns': []});
      return utf8Json({}, 404);
    });
    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);

    await state.sendPasswordResetCode(' a@b.com ');
    await state.verifySignupCode('a@b.com', '123456');
    await state.resetPasswordAndLogin(
        email: 'a@b.com', password: 'Ilove137', code: '123456');

    expect(calls['/user/v2/send-password-reset-code'],
        {'email': 'a@b.com', 'language': 'en'});
    expect(calls['/user/v2/verify-code'], {'email': 'a@b.com', 'code': '123456'});
    expect(calls['/user/v2/reset-password'],
        {'email': 'a@b.com', 'password': 'Ilove137', 'code': '123456'});
    expect(state.api.jwt, newJwt);
    expect(state.loggedIn, isTrue);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('jwt'), newJwt);
  });

  test('deleteAccount calls GET /user/unregister and logs out', () async {
    String? method;
    final client = MockClient((request) async {
      if (request.url.path == '/user/unregister') {
        method = request.method;
        return utf8Json({'s': true, 'm': '정상적으로 탈퇴 되었습니다.'});
      }
      return utf8Json({}, 404);
    });
    SharedPreferences.setMockInitialValues({'jwt': _fakeJwt(7)});
    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(7);
    state.user = UserData.fromJson(_reloadInfoJson());

    await state.deleteAccount();

    expect(method, 'GET');
    expect(state.user, isNull);
    expect(state.api.jwt, isNull);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('jwt'), isNull);
  });

  testWidgets('approval group asks dynamic gji questions, sends verbatim groupQaList, no SnackBar', (tester) async {
    Map<String, dynamic>? joinBody;
    final client = MockClient((request) async {
      final path = request.url.path;
      final body = request.body.isEmpty
          ? null
          : jsonDecode(request.body) as Map<String, dynamic>;
      if (path == '/logs/group/members/v2') {
        return utf8Json({
          's': true,
          'ms': [],
          'gji': {
            'id': 2052971,
            'ua': true,
            'qs': ['hedefin var mı', 'mezun musun 12 mi '],
            'nr': null,
            'gid': 7385743,
          },
        });
      }
      if (path == '/group/join/v2') {
        joinBody = body;
        return utf8Json({
          's': true,
          'g': {'id': 7385743, 't': 'Onaylı Grup', 'im': false, 'wc': 1},
        });
      }
      if (path == '/group/groups/v2') return utf8Json({'s': true, 'gs': []});
      if (path == '/group/list-new-2') {
        return utf8Json({
          's': true,
          'gs': [
            {'id': 7385743, 't': 'Onaylı Grup', 'c': 'YKS', 'on': 'Sahip', 'sn': '', 'mc': 10, 'jc': 3}
          ],
        });
      }
      if (path == '/group/groups/chat-badges') {
        return utf8Json({'s': true, 'badges': []});
      }
      return utf8Json({}, 404);
    });
    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(19423765);
    state.user = UserData.fromJson({..._reloadInfoJson(), 'n': 'NABERSINIZ', 'coid': 22});
    await state.setLanguage('tr');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: Scaffold(body: GroupsView())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Katıl'));
    await tester.pumpAndSettle();

    expect(find.text('Katılım isteği'), findsOneWidget);
    expect(find.text('Bu grup katılım onayı gerektiriyor.'), findsOneWidget);
    expect(find.text('hedefin var mı'), findsOneWidget);
    expect(find.text('mezun musun 12 mi'), findsOneWidget);

    // Empty answers are rejected locally.
    await tester.tap(find.widgetWithText(FilledButton, 'İstek gönder'));
    await tester.pumpAndSettle();
    expect(find.text('Lütfen grubun tüm sorularını yanıtlayın.'), findsOneWidget);
    expect(joinBody, isNull);

    final answers = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(answers.at(0), 'var');
    await tester.enterText(answers.at(1), '12');
    await tester.tap(find.widgetWithText(FilledButton, 'İstek gönder'));
    await tester.pumpAndSettle();

    expect(joinBody, {
      'id': 7385743,
      'release': true,
      'canCam': true,
      'studiconID': null,
      'nickname': 'NABERSINIZ',
      'p': true,
      'profileId': 'account',
      'groupQaList': [
        {'hedefin var mı': 'var'},
        {'mezun musun 12 mi ': '12'},
      ],
    });
    expect(state.isGroupPendingApproval(7385743), isTrue);
    expect(find.text('Onay bekleniyor'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Gruba katıldın'), findsNothing);
  });

  testWidgets('CreateGroupScreen validates title and creates approval/normal groups via POST /group/make/v2', (tester) async {
    Map<String, dynamic>? validateBody;
    Map<String, dynamic>? makeBody;
    var created = false;
    final client = MockClient((request) async {
      final path = request.url.path;
      final body = request.body.isEmpty
          ? null
          : jsonDecode(request.body) as Map<String, dynamic>;
      if (path == '/category/category-by-country') {
        return utf8Json({'s': true, 'cs': []});
      }
      if (path == '/group/make/title/validate') {
        validateBody = body;
        return utf8Json({'s': true});
      }
      if (path == '/group/make/v2') {
        makeBody = body;
        created = true;
        return utf8Json({
          's': true,
          'g': {
            'id': 8154999,
            't': body?['title'] ?? '',
            'c': 'YKS',
            'on': 'NABERSINIZ',
            'sn': body?['notice'] ?? '',
            'mc': body?['maxMemberCount'] ?? 50,
            'jc': 1,
            'im': true,
          },
        });
      }
      if (path == '/group/groups/v2') {
        return utf8Json({
          's': true,
          'gs': created
              ? [
                  {
                    'id': 8154999,
                    't': 'YKS KAMP',
                    'c': 'YKS',
                    'on': 'NABERSINIZ',
                    'sn': 'Kurallar',
                    'mc': 50,
                    'jc': 1,
                  }
                ]
              : [],
        });
      }
      if (path == '/group/list-new-2') return utf8Json({'s': true, 'gs': []});
      if (path == '/group/groups/chat-badges') {
        return utf8Json({'s': true, 'badges': []});
      }
      return utf8Json({}, 404);
    });

    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(19423765);
    state.user = UserData.fromJson({..._reloadInfoJson(), 'n': 'NABERSINIZ', 'ci': 194, 'coid': 22});
    await state.setLanguage('tr');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: CreateGroupScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'YKS KAMP');
    await tester.enterText(find.byType(TextField).at(1), 'Kurallar');
    final toggle = find.byType(SwitchListTile);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Soru ekle'));
    await tester.tap(find.text('Soru ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Hedefin nedir?');

    final createBtn = find.widgetWithText(FilledButton, 'Grup oluştur');
    await tester.ensureVisible(createBtn);
    await tester.pumpAndSettle();
    await tester.tap(createBtn);
    await tester.pumpAndSettle();

    expect(validateBody, {'title': 'YKS KAMP'});
    expect(makeBody, {
      'title': 'YKS KAMP',
      'categoryId': 194,
      'notice': 'Kurallar',
      'goalTime': 5,
      'password': '',
      'maxMemberCount': 50,
      'inviteLink': 'link',
      'new': true,
      'isCam': false,
      'profileId': 'account',
      'questions': ['Hedefin nedir?'],
      'nicknameRule': '',
      'useApproval': true,
    });
    expect(state.joinedGroups.any((g) => g.id == 8154999), isTrue);
  });

  testWidgets('clearNotifications hides cleared alerts across refreshes while HomeScreen exposes (i) settings dialog', (tester) async {
    var serverNotifications = <Map<String, dynamic>>[
      {'id': 'n1', 'tt': 'Grup', 'm': 'GROUP_JOIN_APPROVED', 'ca': '2026-12-26'},
    ];
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/user/notifications') {
        return utf8Json({'s': true, 'ns': serverNotifications});
      }
      if (path == '/group/groups/chat-badges') {
        return utf8Json({'s': true, 'badges': []});
      }
      return utf8Json({}, 404);
    });
    final shell = _RecordingDesktopShell();
    final state = AppState(
      api: YptApi(client: client),
      desktopShell: shell,
      enableBadgePolling: false,
    );
    state.api.jwt = _fakeJwt(19423765);
    state.user = UserData.fromJson({..._reloadInfoJson(), 'n': 'NABERSINIZ'});
    await state.setLanguage('tr');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Open notifications dialog and verify background settings moved out, clear button works.
    await tester.tap(find.byTooltip('Bildirimler'));
    await tester.pumpAndSettle();
    expect(find.text('GROUP_JOIN_APPROVED'), findsOneWidget);
    expect(find.text('Arka Plan ve Bildirim Ayarları'), findsNothing);

    await tester.tap(find.text('Bildirimleri temizle'));
    await tester.pumpAndSettle();
    expect(state.notifications, isEmpty);
    expect(find.text('Henüz bildirim yok'), findsOneWidget);

    // Refreshing does NOT bring back cleared ID 'n1'.
    await state.refreshNotifications(allowDesktopAlert: false);
    expect(state.notifications, isEmpty);

    // A genuinely new notification ID 'n2' still arrives.
    serverNotifications.add({'id': 'n2', 'tt': 'Yeni', 'm': 'Yeni bildirim', 'ca': '2026-12-26'});
    await state.refreshNotifications(allowDesktopAlert: false);
    expect(state.notifications.map((e) => e.id).toList(), ['n2']);

    // Close notifications dialog and open (i) Info & Settings dialog.
    await tester.tap(find.widgetWithText(TextButton, 'Tamam'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bilgi ve Ayarlar'));
    await tester.pumpAndSettle();
    expect(find.text('Bilgi ve Ayarlar'), findsOneWidget);
    expect(find.text('İletişim'), findsOneWidget);
    expect(find.text('forcnt.clone414@slmail.me'), findsOneWidget);
    expect(find.byTooltip('Kopyala'), findsOneWidget);
    expect(find.text('Dil'), findsOneWidget);
    expect(find.text('Arka Plan ve Bildirim Ayarları'), findsOneWidget);
    expect(find.text('Hesabı sil'), findsOneWidget);
  });

  testWidgets('GroupRoomScreen shows error details on member load failure and GroupChatScreen formats alert_server_error_msg', (tester) async {
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/logs/group/members/v2') {
        return utf8Json({'s': false, 'c': '403'});
      }
      if (path == '/chat/group/messages') {
        return utf8Json({'s': false, 'c': 'alert_server_error_msg'});
      }
      return utf8Json({}, 404);
    });
    final state = AppState(api: YptApi(client: client), enableBadgePolling: false);
    state.api.jwt = _fakeJwt(19423765);
    state.user = UserData.fromJson({..._reloadInfoJson(), 'coid': 22});
    await state.setLanguage('tr');

    final group = Group(
      id: 777,
      title: 'Test Grup',
      category: 'YKS',
      owner: 'Owner',
      slogan: '',
      memberCount: 10,
    );
    state.joinedGroups = [group];

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: GroupRoomScreen(group: group, joined: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Üyeler yüklenemedi: 403'), findsOneWidget);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: GroupChatScreen(group: group)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Sunucu bu sohbeti yükleyemedi'), findsOneWidget);
  });
}
