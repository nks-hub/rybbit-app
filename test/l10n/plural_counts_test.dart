import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/utils/formatters.dart';

typedef _Message = String Function(AppLocalizations l10n, int count);

final Map<String, _Message> _messages = {
  'journeySessions': (l, n) =>
      l.journeySessions(pluralCountOf(n), formatNumber(n)),
  'nUsers': (l, n) => l.nUsers(pluralCountOf(n), formatNumber(n)),
  'nSessions': (l, n) => l.nSessions(n),
  'sessionsWithPercentage': (l, n) =>
      l.sessionsWithPercentage(pluralCountOf(n), formatNumber(n), '12.5'),
  'usersOnline': (l, n) => l.usersOnline(n),
  'traitUsersCount': (l, n) =>
      l.traitUsersCount(pluralCountOf(n), formatNumber(n)),
  'nPages': (l, n) => l.nPages(n),
  'chartDataPoints': (l, n) => l.chartDataPoints(n),
  'eventTimelineActions': (l, n) => l.eventTimelineActions(n),
  'occurrences': (l, n) => l.occurrences(pluralCountOf(n), formatNumber(n)),
  'sessionsAffected': (l, n) => l.sessionsAffected(n),
  'siteCount': (l, n) => l.siteCount(n),
  'nMoreItems': (l, n) => l.nMoreItems(n),
};

/// Expected strings per locale and message, for counts 1, 2, 5 and 1500.
const _counts = [1, 2, 5, 1500];

const Map<String, Map<String, List<String>>> _expected = {
  'en': {
    'journeySessions': ['1 session', '2 sessions', '5 sessions', '1.5K sessions'],
    'nUsers': ['1 user', '2 users', '5 users', '1.5K users'],
    'nSessions': ['1 session', '2 sessions', '5 sessions', '1500 sessions'],
    'sessionsWithPercentage': [
      '1 session (12.5%)',
      '2 sessions (12.5%)',
      '5 sessions (12.5%)',
      '1.5K sessions (12.5%)',
    ],
    'usersOnline': [
      '1 user online',
      '2 users online',
      '5 users online',
      '1500 users online',
    ],
    'traitUsersCount': ['1 user', '2 users', '5 users', '1.5K users'],
    'nPages': ['1 page', '2 pages', '5 pages', '1500 pages'],
    'chartDataPoints': [
      'Chart with 1 data point',
      'Chart with 2 data points',
      'Chart with 5 data points',
      'Chart with 1500 data points',
    ],
    'eventTimelineActions': [
      'Event Timeline (1 action)',
      'Event Timeline (2 actions)',
      'Event Timeline (5 actions)',
      'Event Timeline (1500 actions)',
    ],
    'occurrences': [
      '1 occurrence',
      '2 occurrences',
      '5 occurrences',
      '1.5K occurrences',
    ],
    'sessionsAffected': [
      '1 session affected',
      '2 sessions affected',
      '5 sessions affected',
      '1500 sessions affected',
    ],
    'siteCount': ['1 site', '2 sites', '5 sites', '1500 sites'],
    'nMoreItems': ['+1 more', '+2 more', '+5 more', '+1500 more'],
  },
  'cs': {
    'journeySessions': ['1 relace', '2 relace', '5 relací', '1.5K relací'],
    'nUsers': ['1 uživatel', '2 uživatelé', '5 uživatelů', '1.5K uživatelů'],
    'nSessions': ['1 relace', '2 relace', '5 relací', '1500 relací'],
    'sessionsWithPercentage': [
      '1 relace (12.5 %)',
      '2 relace (12.5 %)',
      '5 relací (12.5 %)',
      '1.5K relací (12.5 %)',
    ],
    'usersOnline': [
      '1 uživatel online',
      '2 uživatelé online',
      '5 uživatelů online',
      '1500 uživatelů online',
    ],
    'traitUsersCount': [
      '1 uživatel',
      '2 uživatelé',
      '5 uživatelů',
      '1.5K uživatelů',
    ],
    'nPages': ['1 stránka', '2 stránky', '5 stránek', '1500 stránek'],
    'chartDataPoints': [
      'Graf s 1 datovým bodem',
      'Graf s 2 datovými body',
      'Graf s 5 datovými body',
      'Graf s 1500 datovými body',
    ],
    'eventTimelineActions': [
      'Časová osa událostí (1 akce)',
      'Časová osa událostí (2 akce)',
      'Časová osa událostí (5 akcí)',
      'Časová osa událostí (1500 akcí)',
    ],
    'occurrences': ['1 výskyt', '2 výskyty', '5 výskytů', '1.5K výskytů'],
    'sessionsAffected': [
      '1 dotčená relace',
      '2 dotčené relace',
      '5 dotčených relací',
      '1500 dotčených relací',
    ],
    'siteCount': ['1 web', '2 weby', '5 webů', '1500 webů'],
    'nMoreItems': ['+1 další', '+2 další', '+5 dalších', '+1500 dalších'],
  },
  'pl': {
    'journeySessions': ['1 sesja', '2 sesje', '5 sesji', '1.5K sesji'],
    'nUsers': [
      '1 użytkownik',
      '2 użytkowników',
      '5 użytkowników',
      '1.5K użytkowników',
    ],
    'nSessions': ['1 sesja', '2 sesje', '5 sesji', '1500 sesji'],
    'sessionsWithPercentage': [
      '1 sesja (12.5%)',
      '2 sesje (12.5%)',
      '5 sesji (12.5%)',
      '1.5K sesji (12.5%)',
    ],
    'usersOnline': [
      '1 użytkownik online',
      '2 użytkowników online',
      '5 użytkowników online',
      '1500 użytkowników online',
    ],
    'traitUsersCount': [
      '1 użytkownik',
      '2 użytkowników',
      '5 użytkowników',
      '1.5K użytkowników',
    ],
    'nPages': ['1 strona', '2 strony', '5 stron', '1500 stron'],
    'chartDataPoints': [
      'Wykres z 1 punktem danych',
      'Wykres z 2 punktami danych',
      'Wykres z 5 punktami danych',
      'Wykres z 1500 punktami danych',
    ],
    'eventTimelineActions': [
      'Oś czasu (1 akcja)',
      'Oś czasu (2 akcje)',
      'Oś czasu (5 akcji)',
      'Oś czasu (1500 akcji)',
    ],
    'occurrences': [
      '1 wystąpienie',
      '2 wystąpienia',
      '5 wystąpień',
      '1.5K wystąpień',
    ],
    'sessionsAffected': [
      '1 dotknięta sesja',
      '2 dotknięte sesje',
      '5 dotkniętych sesji',
      '1500 dotkniętych sesji',
    ],
    'siteCount': ['1 witryna', '2 witryny', '5 witryn', '1500 witryn'],
  },
  'de': {
    'journeySessions': [
      '1 Sitzung',
      '2 Sitzungen',
      '5 Sitzungen',
      '1.5K Sitzungen',
    ],
    'nUsers': ['1 Benutzer', '2 Benutzer', '5 Benutzer', '1.5K Benutzer'],
    'nSessions': ['1 Sitzung', '2 Sitzungen', '5 Sitzungen', '1500 Sitzungen'],
    'sessionsWithPercentage': [
      '1 Sitzung (12.5%)',
      '2 Sitzungen (12.5%)',
      '5 Sitzungen (12.5%)',
      '1.5K Sitzungen (12.5%)',
    ],
    'nPages': ['1 Seite', '2 Seiten', '5 Seiten', '1500 Seiten'],
    'chartDataPoints': [
      'Diagramm mit 1 Datenpunkt',
      'Diagramm mit 2 Datenpunkten',
      'Diagramm mit 5 Datenpunkten',
      'Diagramm mit 1500 Datenpunkten',
    ],
    'occurrences': [
      '1 Vorkommnis',
      '2 Vorkommnisse',
      '5 Vorkommnisse',
      '1.5K Vorkommnisse',
    ],
    'sessionsAffected': [
      '1 betroffene Sitzung',
      '2 betroffene Sitzungen',
      '5 betroffene Sitzungen',
      '1500 betroffene Sitzungen',
    ],
  },
  'ja': {
    'journeySessions': ['1セッション', '2セッション', '5セッション', '1.5Kセッション'],
    'nUsers': ['1人のユーザー', '2人のユーザー', '5人のユーザー', '1.5K人のユーザー'],
    'nSessions': ['1セッション', '2セッション', '5セッション', '1500セッション'],
    'sessionsWithPercentage': [
      '1セッション (12.5%)',
      '2セッション (12.5%)',
      '5セッション (12.5%)',
      '1.5Kセッション (12.5%)',
    ],
    'usersOnline': [
      '1人のユーザーがオンライン',
      '2人のユーザーがオンライン',
      '5人のユーザーがオンライン',
      '1500人のユーザーがオンライン',
    ],
    'occurrences': ['1 発生回数', '2 発生回数', '5 発生回数', '1.5K 発生回数'],
  },
  'es': {
    'journeySessions': ['1 sesión', '2 sesiones', '5 sesiones', '1.5K sesiones'],
  },
  'fr': {
    'journeySessions': ['1 session', '2 sessions', '5 sessions', '1.5K sessions'],
  },
  'it': {
    'journeySessions': ['1 sessione', '2 sessioni', '5 sessioni', '1.5K sessioni'],
    'nMoreItems': ['+1 altro', '+2 altri', '+5 altri', '+1500 altri'],
  },
  'pt': {
    'journeySessions': ['1 sessão', '2 sessões', '5 sessões', '1.5K sessões'],
  },
  'ko': {
    'journeySessions': ['1 세션', '2 세션', '5 세션', '1.5K 세션'],
  },
  'zh': {
    'journeySessions': ['1个会话', '2个会话', '5个会话', '1.5K个会话'],
  },
};

void main() {
  for (final MapEntry(key: locale, value: messages) in _expected.entries) {
    final l10n = lookupAppLocalizations(Locale(locale));
    for (final MapEntry(key: name, value: strings) in messages.entries) {
      test('$locale $name agrees with counts ${_counts.join(', ')}', () {
        expect(
          [for (final count in _counts) _messages[name]!(l10n, count)],
          strings,
        );
      });
    }
  }

  test('pl abbreviated count does not follow the last digits of the exact one',
      () {
    final l10n = lookupAppLocalizations(const Locale('pl'));
    expect(
      [
        for (final count in [1002, 1022, 2003, 1200000])
          _messages['journeySessions']!(l10n, count),
      ],
      ['1.0K sesji', '1.0K sesji', '2.0K sesji', '1.2M sesji'],
    );
  });
}
