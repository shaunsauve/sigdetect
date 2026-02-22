class SearchEntry {
  final String query;
  final DateTime timestamp;

  SearchEntry({required this.query, required this.timestamp});

  Map<String, dynamic> toJson() => {
        'query': query,
        'timestamp': timestamp.toIso8601String(),
      };

  factory SearchEntry.fromJson(Map<String, dynamic> json) => SearchEntry(
        query: json['query'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}
