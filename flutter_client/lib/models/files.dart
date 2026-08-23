import 'package:freezed_annotation/freezed_annotation.dart';

part 'files.freezed.dart';
part 'files.g.dart';

@freezed
abstract class FileBrowseEntry with _$FileBrowseEntry {
  const factory FileBrowseEntry({
    required String name,
    required String path,
    required bool isDir,

    /// One line of detail under the name, supplied only by an indexed remote
    /// store — "TheTVDB Catalogs 1.0.0 · 12 KB", or a folder's package count.
    /// A local filesystem listing has nothing to say here and omits it.
    String? subtitle,
  }) = _FileBrowseEntry;

  factory FileBrowseEntry.fromJson(Map<String, dynamic> json) =>
      _$FileBrowseEntryFromJson(json);
}

@freezed
abstract class FileBrowseResponse with _$FileBrowseResponse {
  const factory FileBrowseResponse({
    required String path,
    String? parent,
    required List<FileBrowseEntry> entries,

    /// Name the remote store calls itself, when the listing came from one.
    String? store,
  }) = _FileBrowseResponse;

  factory FileBrowseResponse.fromJson(Map<String, dynamic> json) =>
      _$FileBrowseResponseFromJson(json);
}
