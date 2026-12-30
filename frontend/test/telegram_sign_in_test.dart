import 'dart:convert';

import 'package:farmyerng/data/telegram_auth_api.dart';
import 'package:farmyerng/widgets/auth/telegram_sign_in.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Fake backend: start, then [pendingPolls] pending answers, then [finalPoll].
TelegramAuthApi fakeApi({
  required int pendingPolls,
  required http.Response Function() finalPoll,
  List<String>? calls,
}) {
  var polls = 0;
  return TelegramAuthApi(
    client: MockClient((req) async {
      calls?.add(req.url.path);
      if (req.url.path.endsWith('/auth/telegram')) {
        return http.Response(
          jsonEncode({
            'data': {
              'code': 'abc',
              'poll_token': 'secret',
              'bot_url': 'https://t.me/FarmYerngBot?start=abc',
              'poll_interval': 2,
            },
          }),
          201,
        );
      }
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body, {'code': 'abc', 'poll_token': 'secret'});
      if (polls++ < pendingPolls) {
        return http.Response('{"status":"pending"}', 202);
      }
      return finalPoll();
    }),
  );
}

/// Opens the sheet and returns a getter for what it popped with.
Future<TelegramSignedIn? Function()> openSheet(
  WidgetTester tester,
  TelegramAuthApi api,
  List<Uri> launched,
) async {
  TelegramSignedIn? result;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              result = await showModalBottomSheet<TelegramSignedIn>(
                context: context,
                isScrollControlled: true,
                builder: (_) => TelegramWaitSheet(
                  api: api,
                  launch: (url) async {
                    launched.add(url);
                    return true;
                  },
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  return () => result;
}

void main() {
  testWidgets('opens the bot and returns the signed-in user', (tester) async {
    final launched = <Uri>[];
    final api = fakeApi(
      pendingPolls: 1,
      finalPoll: () => http.Response(
        jsonEncode({
          'status': 'completed',
          'token': '1|token',
          'is_new_user': true,
          'user': {'id': 9, 'name': 'Sokha Chan', 'telegram_username': 'sokha'},
        }),
        200,
      ),
    );

    final result = await openSheet(tester, api, launched);

    expect(find.text('Continue in Telegram'), findsOneWidget);
    expect(launched, [Uri.parse('https://t.me/FarmYerngBot?start=abc')]);

    await tester.pump(const Duration(seconds: 2)); // pending
    expect(result(), isNull);
    await tester.pump(const Duration(seconds: 2)); // completed
    await tester.pumpAndSettle();

    expect(find.text('Continue in Telegram'), findsNothing);
    expect(result()?.token, '1|token');
    expect(result()?.user.name, 'Sokha Chan');
    expect(result()?.isNewUser, isTrue);
  });

  testWidgets('an expired request offers to try again', (tester) async {
    final launched = <Uri>[];
    final calls = <String>[];
    final api = fakeApi(
      pendingPolls: 0,
      finalPoll: () => http.Response('{"status":"expired"}', 410),
      calls: calls,
    );
    await openSheet(tester, api, launched);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.textContaining('expired'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);

    await tester.tap(find.text('Try Again'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls.where((p) => p.endsWith('/auth/telegram')).length, 2);
    expect(launched.length, 2);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Continue in Telegram'), findsNothing);
  });
}
