import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/search_entry.dart';

class SearchHistory {
  static const _kKey = 'sh_entries';
  static const _kMaxEntries = 5;

  final SharedPreferences _prefs;
  List<SearchEntry> _entries = [];

  SearchHistory(this._prefs) {
    _load();
  }

  List<SearchEntry> get entries => List.unmodifiable(_entries);

  void add(String query) {
    if (query.trim().isEmpty) return;
    _entries.removeWhere((e) => e.query == query);
    _entries.insert(0, SearchEntry(query: query, timestamp: DateTime.now()));
    if (_entries.length > _kMaxEntries) {
      _entries = _entries.sublist(0, _kMaxEntries);
    }
    _persist();
  }

  void _load() {
    final raw = _prefs.getString(_kKey);
    if (raw == null) return;
    try {
      final list = jsonDecode(raw) as List;
      _entries = list
          .map((e) => SearchEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {}
  }

  void _persist() {
    _prefs.setString(_kKey, jsonEncode(_entries.map((e) => e.toJson()).toList()));
  }
}
