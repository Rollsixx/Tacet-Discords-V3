import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/app_data.dart';
import 'package:tacet_discords_dev/features/shell/staging_status.dart';

const validHome = <String,Object?>{
  'boards': <Json>[],
  'featured': <Json>[],
  'topPlayers': <Json>[],
  'topPlayersUpdatedAt': '2026-01-01T00:00:00Z',
  'nextShuffleAt': null,
  'rotationCycle': 1,
  'featuredThisCycle': 0,
  'rotationPoolSize': 0,
};

void main() {
  for (final valid in [true,false]) {
    testWidgets('staging frame reports ${valid ? 'ready' : 'typed decoding failure'}', (tester) async {
      final requests = <String>[];
      final messages = <String>[];
      final previousPrint = debugPrint;
      debugPrint = (String? message,{int? wrapWidth}) {
        if (message != null) messages.add(message);
      };
      try {
        final api = ApiClient(
          origin: Uri.parse('http://127.0.0.1:3210'),
          clientFactory: () => MockClient((request) async {
            requests.add(request.url.path);
            final Object body = request.url.path == '/api/health'
              ? <String,Object?>{'ok':true,'database':'ready'}
              : valid ? validHome : <String,Object?>{'boards':'invalid'};
            return http.Response(jsonEncode(body),200,headers: const {
              'x-tacet-environment':'isolated-local',
              'content-type':'application/json',
            });
          }),
        );
        final data = AppData(api);
        addTearDown(data.dispose);
        await tester.pumpWidget(MaterialApp(home: AppDataScope(
          data: data,
          child: const Scaffold(body: StagingStatus()),
        )));
        await tester.pumpAndSettle();
        expect(requests,['/api/health','/api/public/home']);
        expect(find.text(valid ? 'Staging database ready' : 'Isolated backend unavailable'),findsOneWidget);
        expect(find.text(valid ? 'Isolated backend unavailable' : 'Staging database ready'),findsNothing);
        expect(messages.where((message)=>message.startsWith('TACET_STAGING_FRAME:')),
          [valid ? 'TACET_STAGING_FRAME:ready' : 'TACET_STAGING_FRAME:failed:invalidResponse']);
        expect(tester.takeException(),isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        debugPrint = previousPrint;
      }
    });
  }
}
