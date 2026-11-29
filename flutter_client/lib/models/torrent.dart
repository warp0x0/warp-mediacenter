import 'package:freezed_annotation/freezed_annotation.dart';

part 'torrent.freezed.dart';
part 'torrent.g.dart';

@freezed
abstract class TorrentSearchRequest with _$TorrentSearchRequest {
  const factory TorrentSearchRequest({
    required String query,
    String? mediaType,
    String? tmdbId,
    int? season,
    int? episode,
    int? year,
    int? limit,
  }) = _TorrentSearchRequest;

  factory TorrentSearchRequest.fromJson(Map<String, dynamic> json) =>
      _$TorrentSearchRequestFromJson(json);
}

@freezed
abstract class TorrentResult with _$TorrentResult {
  const factory TorrentResult({
    required String name,
    required String hash,
    required String magnet,
    required int seeders,
    required int leechers,
    required String size,
    required int sizeBytes,
    required String sourceSite,
    required String quality,
    required double matchScore,
    required String uploader,
    required String date,
  }) = _TorrentResult;

  factory TorrentResult.fromJson(Map<String, dynamic> json) =>
      _$TorrentResultFromJson(json);
}

@freezed
abstract class TorrentSearchResponse with _$TorrentSearchResponse {
  const factory TorrentSearchResponse({
    required List<TorrentResult> filtered,
    required List<TorrentResult> unfiltered,
    required String query,
    required String mediaType,
    // The active resolver plugin, or null when none is enabled.
    ResolverInfo? resolver,
  }) = _TorrentSearchResponse;

  factory TorrentSearchResponse.fromJson(Map<String, dynamic> json) =>
      _$TorrentSearchResponseFromJson(json);
}

@freezed
abstract class ResolverInfo with _$ResolverInfo {
  const factory ResolverInfo({required String id, required String name}) =
      _ResolverInfo;

  factory ResolverInfo.fromJson(Map<String, dynamic> json) =>
      _$ResolverInfoFromJson(json);
}

@freezed
abstract class TorrentResolveResponse with _$TorrentResolveResponse {
  const factory TorrentResolveResponse({
    required String jobId,
    required String state,
  }) = _TorrentResolveResponse;

  factory TorrentResolveResponse.fromJson(Map<String, dynamic> json) =>
      _$TorrentResolveResponseFromJson(json);
}

@freezed
abstract class TorrentStreamResponse with _$TorrentStreamResponse {
  const factory TorrentStreamResponse({
    required String jobId,
    required String streamUrl,
    String? fileName,
  }) = _TorrentStreamResponse;

  factory TorrentStreamResponse.fromJson(Map<String, dynamic> json) =>
      _$TorrentStreamResponseFromJson(json);
}
