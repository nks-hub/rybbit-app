import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/features/session_replay/data/models.dart';

void main() {
  test('reads the field names the replay list returns', () {
    final session = ReplaySession.fromJson({
      'session_id': 'abc',
      'start_time': '2026-01-01 10:00:00',
      'end_time': '2026-01-01 10:01:30',
      'duration_ms': 90000,
      'page_url': 'https://example.com/pricing',
      'event_count': 12,
    });

    expect(session.sessionStart, '2026-01-01 10:00:00');
    expect(session.sessionEnd, '2026-01-01 10:01:30');
    expect(session.sessionDuration, 90);
    expect(session.entryPage, 'https://example.com/pricing');
    expect(session.pageviews, isNull);
  });

  test('falls back to the old names', () {
    final session = ReplaySession.fromJson({
      'session_id': 'abc',
      'session_start': '2026-01-01 10:00:00',
      'session_end': '2026-01-01 10:01:00',
      'session_duration': 60,
      'entry_page': '/home',
      'pageviews': 3,
    });

    expect(session.sessionStart, '2026-01-01 10:00:00');
    expect(session.sessionEnd, '2026-01-01 10:01:00');
    expect(session.sessionDuration, 60);
    expect(session.entryPage, '/home');
    expect(session.pageviews, 3);
  });
}
