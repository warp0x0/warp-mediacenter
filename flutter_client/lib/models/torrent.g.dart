// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'torrent.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_TorrentSearchRequest _$TorrentSearchRequestFromJson(
  Map<String, dynamic> json,
) => _TorrentSearchRequest(
  query: json['query'] as String,
  mediaType: json['media_type'] as String?,
  tmdbId: json['tmdb_id'] as String?,
  season: (json['season'] as num?)?.toInt(),
  episode: (json['episode'] as num?)?.toInt(),
  year: (json['year'] as num?)?.toInt(),
  limit: (json['limit'] as num?)?.toInt(),
);

Map<String, dynamic> _$TorrentSearchRequestToJson(
  _TorrentSearchRequest instance,
) => <String, dynamic>{
  'query': instance.query,
  'media_type': instance.mediaType,
  'tmdb_id': instance.tmdbId,
  'season': instance.season,
  'episode': instance.episode,
  'year': instance.year,
  'limit': instance.limit,
};

_TorrentResult _$TorrentResultFromJson(Map<String, dynamic> json) =>
    _TorrentResult(
      name: json['name'] as String,
      hash: json['hash'] as String,
      magnet: json['magnet'] as String,
      seeders: (json['seeders'] as num).toInt(),
      leechers: (json['leechers'] as num).toInt(),
      size: json['size'] as String,
      sizeBytes: (json['size_bytes'] as num).toInt(),
      sourceSite: json['source_site'] as String,
      quality: json['quality'] as String,
      matchScore: (json['match_score'] as num).toDouble(),
      uploader: json['uploader'] as String,
      date: json['date'] as String,
    );

Map<String, dynamic> _$TorrentResultToJson(_TorrentResult instance) =>
    <String, dynamic>{
      'name': instance.name,
      'hash': instance.hash,
      'magnet': instance.magnet,
      'seeders': instance.seeders,
      'leechers': instance.leechers,
      'size': instance.size,
      'size_bytes': instance.sizeBytes,
      'source_site': instance.sourceSite,
      'quality': instance.quality,
      'match_score': instance.matchScore,
      'uploader': instance.uploader,
      'date': instance.date,
    };

_TorrentSearchResponse _$TorrentSearchResponseFromJson(
  Map<String, dynamic> json,
) => _TorrentSearchResponse(
  filtered: (json['filtered'] as List<dynamic>)
      .map((e) => TorrentResult.fromJson(e as Map<String, dynamic>))
      .toList(),
  unfiltered: (json['unfiltered'] as List<dynamic>)
      .map((e) => TorrentResult.fromJson(e as Map<String, dynamic>))
      .toList(),
  query: json['query'] as String,
  mediaType: json['media_type'] as String,
  resolver: json['resolver'] == null
      ? null
      : ResolverInfo.fromJson(json['resolver'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TorrentSearchResponseToJson(
  _TorrentSearchResponse instance,
) => <String, dynamic>{
  'filtered': instance.filtered.map((e) => e.toJson()).toList(),
  'unfiltered': instance.unfiltered.map((e) => e.toJson()).toList(),
  'query': instance.query,
  'media_type': instance.mediaType,
  'resolver': instance.resolver?.toJson(),
};

_ResolverInfo _$ResolverInfoFromJson(Map<String, dynamic> json) =>
    _ResolverInfo(id: json['id'] as String, name: json['name'] as String);

Map<String, dynamic> _$ResolverInfoToJson(_ResolverInfo instance) =>
    <String, dynamic>{'id': instance.id, 'name': instance.name};

_TorrentResolveResponse _$TorrentResolveResponseFromJson(
  Map<String, dynamic> json,
) => _TorrentResolveResponse(
  jobId: json['job_id'] as String,
  state: json['state'] as String,
);

Map<String, dynamic> _$TorrentResolveResponseToJson(
  _TorrentResolveResponse instance,
) => <String, dynamic>{'job_id': instance.jobId, 'state': instance.state};

_TorrentStreamResponse _$TorrentStreamResponseFromJson(
  Map<String, dynamic> json,
) => _TorrentStreamResponse(
  jobId: json['job_id'] as String,
  streamUrl: json['stream_url'] as String,
  fileName: json['file_name'] as String?,
);

Map<String, dynamic> _$TorrentStreamResponseToJson(
  _TorrentStreamResponse instance,
) => <String, dynamic>{
  'job_id': instance.jobId,
  'stream_url': instance.streamUrl,
  'file_name': instance.fileName,
};
