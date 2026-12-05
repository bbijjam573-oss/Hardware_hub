Future<String?> readDatabase() async => null;
Future<void> writeDatabase(String contents) async {
  throw UnsupportedError('No JSON storage is available on this platform.');
}

Future<String> databaseLocation() async => 'Unavailable';
Future<void> exportJson(String contents) async {
  throw UnsupportedError('JSON export is not available on this platform.');
}
