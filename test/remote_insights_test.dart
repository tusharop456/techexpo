import 'dart:convert';
import 'package:child_safety_monitor/data/models/activity_log.dart';
import 'package:child_safety_monitor/services/gemini_insight_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final mode in ['disabled', 'error', 'empty', 'success']) {
    test('Remote insights: $mode retains local analysis', () async {
      final calls = <http.Request>[];
      final service = GeminiInsightService(client: MockClient((request) async {
        if (request.url.path == '/health') {
          return http.Response(
              jsonEncode(
                  {'status': 'online', 'insights_enabled': mode != 'disabled'}),
              200);
        }
        calls.add(request);
        if (mode == 'error') return http.Response('{}', 502);
        return http.Response(
            jsonEncode(
                {'summary': mode == 'empty' ? ' ' : 'Synthetic summary'}),
            200);
      }));
      await service.initialize();
      final now = DateTime.now();
      final today = ActivityLog(
          id: 'event',
          childId: 'demo',
          screenTime: 60,
          timestamp: now,
          category: ActivityCategory.education);
      final result = await service.generateInsights(
        childId: 'demo',
        childName: 'Fixture',
        historicalData: [
          today.copyWith(
              screenTime: 10, timestamp: now.subtract(const Duration(days: 1)))
        ],
        todayData: [today],
      );
      expect(result.any((i) => i.title == 'Usage Spike Detected'), isTrue);
      expect(result.any((i) => i.message == 'Synthetic summary'),
          mode == 'success');
      expect(calls.length, mode == 'disabled' ? 0 : 1);
      if (calls.isNotEmpty) {
        expect(calls.single.url.path, '/insights/generate');
        final body = jsonDecode(calls.single.body);
        expect(body['logs'].single['app_name'], 'Unspecified');
        expect(body['logs'].single.containsKey('child_id'), isFalse);
      }
    });
  }
}
