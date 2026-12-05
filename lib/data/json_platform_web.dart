// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:convert';
import 'dart:html' as html;

const _key = 'hardware_hub_database_v2';

Future<String?> readDatabase() async => html.window.localStorage[_key];

Future<void> writeDatabase(String contents) async {
  html.window.localStorage[_key] = contents;
}

Future<String> databaseLocation() async => 'Browser storage (JSON format)';

Future<void> exportJson(String contents) async {
  final blob = html.Blob([utf8.encode(contents)], 'application/json');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.AnchorElement(href: url)
    ..download = 'hardware_hub_backup.json'
    ..click();
  html.Url.revokeObjectUrl(url);
}
