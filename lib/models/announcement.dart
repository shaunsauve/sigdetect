class Announcement {
  final String html;
  final bool showDialog;

  Announcement({required this.html, required this.showDialog});

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        html: json['html'] as String? ?? '',
        showDialog: json['show_dialog'] as bool? ?? false,
      );
}
