import 'dart:convert';

/// Asal nada di pustaka.
enum SoundSource {
  /// Nada bawaan perangkat, dipilih lewat pemilih nada sistem.
  system,

  /// File audio yang diunggah; salinannya ada di folder Notifications/GroU.
  upload,
}

/// Satu nada dering di pustaka.
class NotificationSound {
  final String uri;
  final String title;
  final SoundSource source;

  const NotificationSound({required this.uri, required this.title, required this.source});

  Map<String, Object> toJson() => {'uri': uri, 'title': title, 'source': source.name};

  static NotificationSound? fromJson(Object? json) {
    if (json is! Map) return null;
    final uri = json['uri'];
    final title = json['title'];
    if (uri is! String || title is! String) return null;
    final source = SoundSource.values.where((s) => s.name == json['source']).firstOrNull ?? SoundSource.system;
    return NotificationSound(uri: uri, title: title, source: source);
  }

  /// Pustaka tersimpan sebagai satu teks JSON; entri rusak dilewati.
  static List<NotificationSound> decodeList(String? stored) {
    if (stored == null || stored.isEmpty) return [];
    try {
      final list = jsonDecode(stored);
      if (list is! List) return [];
      return list.map(fromJson).nonNulls.toList();
    } on FormatException {
      return [];
    }
  }

  static String encodeList(List<NotificationSound> sounds) => jsonEncode([for (final s in sounds) s.toJson()]);
}
