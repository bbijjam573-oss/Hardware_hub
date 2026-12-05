import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<File> _databaseFile() async {
  final directory = await getApplicationSupportDirectory();
  if (!await directory.exists()) await directory.create(recursive: true);
  return File(
    '${directory.path}${Platform.pathSeparator}hardware_hub_database.json',
  );
}

Future<String?> readDatabase() async {
  final file = await _databaseFile();
  if (!await file.exists()) return null;
  return file.readAsString();
}

Future<void> writeDatabase(String contents) async {
  final file = await _databaseFile();
  await file.writeAsString(contents, flush: true);
}

Future<String> databaseLocation() async => (await _databaseFile()).path;

Future<void> exportJson(String contents) async {
  final downloads = await getDownloadsDirectory();
  final directory = downloads ?? await getApplicationSupportDirectory();
  if (!await directory.exists()) await directory.create(recursive: true);
  final file = File(
    '${directory.path}${Platform.pathSeparator}hardware_hub_backup.json',
  );
  await file.writeAsString(contents, flush: true);
}
