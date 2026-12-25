// Rybbit converts numeric-looking ClickHouse strings to JSON numbers, so a
// page title "2024" or a browser version "17.4" arrives as a number.

String asString(Object? value) => value?.toString() ?? '';

String? asStringOrNull(Object? value) => value?.toString();
