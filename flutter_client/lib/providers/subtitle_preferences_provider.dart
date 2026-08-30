import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kSubtitleLanguageKey = 'subtitle_language';
const _kDefaultSubtitleLanguage = 'eng';

class SubtitleLanguageOption {
  final String code;
  final String label;

  const SubtitleLanguageOption(this.code, this.label);
}

const subtitleLanguageOptions = [
  SubtitleLanguageOption('eng', 'English'),
  SubtitleLanguageOption('fra', 'French'),
  SubtitleLanguageOption('deu', 'German'),
  SubtitleLanguageOption('spa', 'Spanish'),
];

String normalizeSubtitleLanguage(String value) {
  final normalized = value.trim().toLowerCase();
  for (final option in subtitleLanguageOptions) {
    if (option.code == normalized) return normalized;
  }
  return _kDefaultSubtitleLanguage;
}

String subtitleLanguageLabel(String code) {
  final normalized = normalizeSubtitleLanguage(code);
  for (final option in subtitleLanguageOptions) {
    if (option.code == normalized) return option.label;
  }
  return 'English';
}

final subtitleLanguageProvider =
    NotifierProvider<SubtitleLanguageNotifier, String>(
      SubtitleLanguageNotifier.new,
    );

class SubtitleLanguageNotifier extends Notifier<String> {
  final String _initial;

  SubtitleLanguageNotifier([this._initial = _kDefaultSubtitleLanguage]);

  @override
  String build() => normalizeSubtitleLanguage(_initial);

  void update(String code) => state = normalizeSubtitleLanguage(code);
}

Future<String> loadSavedSubtitleLanguage() async {
  final prefs = await SharedPreferences.getInstance();
  return normalizeSubtitleLanguage(
    prefs.getString(_kSubtitleLanguageKey) ?? _kDefaultSubtitleLanguage,
  );
}

Future<void> saveSubtitleLanguage(String code) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kSubtitleLanguageKey, normalizeSubtitleLanguage(code));
}
