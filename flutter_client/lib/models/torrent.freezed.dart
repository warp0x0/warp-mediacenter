// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'torrent.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$TorrentSearchRequest {

 String get query; String? get mediaType; String? get tmdbId; int? get season; int? get episode; int? get year; int? get limit;
/// Create a copy of TorrentSearchRequest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TorrentSearchRequestCopyWith<TorrentSearchRequest> get copyWith => _$TorrentSearchRequestCopyWithImpl<TorrentSearchRequest>(this as TorrentSearchRequest, _$identity);

  /// Serializes this TorrentSearchRequest to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TorrentSearchRequest;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TorrentSearchRequest&&(identical(other.query, _this.query) || other.query == _this.query)&&(identical(other.mediaType, _this.mediaType) || other.mediaType == _this.mediaType)&&(identical(other.tmdbId, _this.tmdbId) || other.tmdbId == _this.tmdbId)&&(identical(other.season, _this.season) || other.season == _this.season)&&(identical(other.episode, _this.episode) || other.episode == _this.episode)&&(identical(other.year, _this.year) || other.year == _this.year)&&(identical(other.limit, _this.limit) || other.limit == _this.limit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TorrentSearchRequest;
  return Object.hash(runtimeType,_this.query,_this.mediaType,_this.tmdbId,_this.season,_this.episode,_this.year,_this.limit);
}

@override
String toString() {
  final _this = this as TorrentSearchRequest;
  return 'TorrentSearchRequest(query: ${_this.query}, mediaType: ${_this.mediaType}, tmdbId: ${_this.tmdbId}, season: ${_this.season}, episode: ${_this.episode}, year: ${_this.year}, limit: ${_this.limit})';
}


}

/// @nodoc
abstract mixin class $TorrentSearchRequestCopyWith<$Res>  {
  factory $TorrentSearchRequestCopyWith(TorrentSearchRequest value, $Res Function(TorrentSearchRequest) _then) = _$TorrentSearchRequestCopyWithImpl;
@useResult
$Res call({
 String query, String? mediaType, String? tmdbId, int? season, int? episode, int? year, int? limit
});




}
/// @nodoc
class _$TorrentSearchRequestCopyWithImpl<$Res>
    implements $TorrentSearchRequestCopyWith<$Res> {
  _$TorrentSearchRequestCopyWithImpl(this._self, this._then);

  final TorrentSearchRequest _self;
  final $Res Function(TorrentSearchRequest) _then;

/// Create a copy of TorrentSearchRequest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? query = null,Object? mediaType = freezed,Object? tmdbId = freezed,Object? season = freezed,Object? episode = freezed,Object? year = freezed,Object? limit = freezed,}) {
  return _then(TorrentSearchRequest(
query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,mediaType: freezed == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String?,tmdbId: freezed == tmdbId ? _self.tmdbId : tmdbId // ignore: cast_nullable_to_non_nullable
as String?,season: freezed == season ? _self.season : season // ignore: cast_nullable_to_non_nullable
as int?,episode: freezed == episode ? _self.episode : episode // ignore: cast_nullable_to_non_nullable
as int?,year: freezed == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int?,limit: freezed == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [TorrentSearchRequest].
extension TorrentSearchRequestPatterns on TorrentSearchRequest {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TorrentSearchRequest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TorrentSearchRequest() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TorrentSearchRequest value)  $default,){
final _that = this;
switch (_that) {
case _TorrentSearchRequest():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TorrentSearchRequest value)?  $default,){
final _that = this;
switch (_that) {
case _TorrentSearchRequest() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String query,  String? mediaType,  String? tmdbId,  int? season,  int? episode,  int? year,  int? limit)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TorrentSearchRequest() when $default != null:
return $default(_that.query,_that.mediaType,_that.tmdbId,_that.season,_that.episode,_that.year,_that.limit);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String query,  String? mediaType,  String? tmdbId,  int? season,  int? episode,  int? year,  int? limit)  $default,) {final _that = this;
switch (_that) {
case _TorrentSearchRequest():
return $default(_that.query,_that.mediaType,_that.tmdbId,_that.season,_that.episode,_that.year,_that.limit);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String query,  String? mediaType,  String? tmdbId,  int? season,  int? episode,  int? year,  int? limit)?  $default,) {final _that = this;
switch (_that) {
case _TorrentSearchRequest() when $default != null:
return $default(_that.query,_that.mediaType,_that.tmdbId,_that.season,_that.episode,_that.year,_that.limit);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TorrentSearchRequest implements TorrentSearchRequest {
  const _TorrentSearchRequest({required this.query, this.mediaType, this.tmdbId, this.season, this.episode, this.year, this.limit});
  factory _TorrentSearchRequest.fromJson(Map<String, dynamic> json) => _$TorrentSearchRequestFromJson(json);

@override final  String query;
@override final  String? mediaType;
@override final  String? tmdbId;
@override final  int? season;
@override final  int? episode;
@override final  int? year;
@override final  int? limit;

/// Create a copy of TorrentSearchRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TorrentSearchRequestCopyWith<_TorrentSearchRequest> get copyWith => __$TorrentSearchRequestCopyWithImpl<_TorrentSearchRequest>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TorrentSearchRequestToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TorrentSearchRequest&&(identical(other.query, query) || other.query == query)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.tmdbId, tmdbId) || other.tmdbId == tmdbId)&&(identical(other.season, season) || other.season == season)&&(identical(other.episode, episode) || other.episode == episode)&&(identical(other.year, year) || other.year == year)&&(identical(other.limit, limit) || other.limit == limit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,query,mediaType,tmdbId,season,episode,year,limit);
}

@override
String toString() {
    return 'TorrentSearchRequest(query: $query, mediaType: $mediaType, tmdbId: $tmdbId, season: $season, episode: $episode, year: $year, limit: $limit)';
}


}

/// @nodoc
abstract mixin class _$TorrentSearchRequestCopyWith<$Res> implements $TorrentSearchRequestCopyWith<$Res> {
  factory _$TorrentSearchRequestCopyWith(_TorrentSearchRequest value, $Res Function(_TorrentSearchRequest) _then) = __$TorrentSearchRequestCopyWithImpl;
@override @useResult
$Res call({
 String query, String? mediaType, String? tmdbId, int? season, int? episode, int? year, int? limit
});




}
/// @nodoc
class __$TorrentSearchRequestCopyWithImpl<$Res>
    implements _$TorrentSearchRequestCopyWith<$Res> {
  __$TorrentSearchRequestCopyWithImpl(this._self, this._then);

  final _TorrentSearchRequest _self;
  final $Res Function(_TorrentSearchRequest) _then;

/// Create a copy of TorrentSearchRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? query = null,Object? mediaType = freezed,Object? tmdbId = freezed,Object? season = freezed,Object? episode = freezed,Object? year = freezed,Object? limit = freezed,}) {
  return _then(_TorrentSearchRequest(
query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,mediaType: freezed == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String?,tmdbId: freezed == tmdbId ? _self.tmdbId : tmdbId // ignore: cast_nullable_to_non_nullable
as String?,season: freezed == season ? _self.season : season // ignore: cast_nullable_to_non_nullable
as int?,episode: freezed == episode ? _self.episode : episode // ignore: cast_nullable_to_non_nullable
as int?,year: freezed == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int?,limit: freezed == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}


/// @nodoc
mixin _$TorrentResult {

 String get name; String get hash; String get magnet; int get seeders; int get leechers; String get size; int get sizeBytes; String get sourceSite; String get quality; double get matchScore; String get uploader; String get date;
/// Create a copy of TorrentResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TorrentResultCopyWith<TorrentResult> get copyWith => _$TorrentResultCopyWithImpl<TorrentResult>(this as TorrentResult, _$identity);

  /// Serializes this TorrentResult to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TorrentResult;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TorrentResult&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.hash, _this.hash) || other.hash == _this.hash)&&(identical(other.magnet, _this.magnet) || other.magnet == _this.magnet)&&(identical(other.seeders, _this.seeders) || other.seeders == _this.seeders)&&(identical(other.leechers, _this.leechers) || other.leechers == _this.leechers)&&(identical(other.size, _this.size) || other.size == _this.size)&&(identical(other.sizeBytes, _this.sizeBytes) || other.sizeBytes == _this.sizeBytes)&&(identical(other.sourceSite, _this.sourceSite) || other.sourceSite == _this.sourceSite)&&(identical(other.quality, _this.quality) || other.quality == _this.quality)&&(identical(other.matchScore, _this.matchScore) || other.matchScore == _this.matchScore)&&(identical(other.uploader, _this.uploader) || other.uploader == _this.uploader)&&(identical(other.date, _this.date) || other.date == _this.date));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TorrentResult;
  return Object.hash(runtimeType,_this.name,_this.hash,_this.magnet,_this.seeders,_this.leechers,_this.size,_this.sizeBytes,_this.sourceSite,_this.quality,_this.matchScore,_this.uploader,_this.date);
}

@override
String toString() {
  final _this = this as TorrentResult;
  return 'TorrentResult(name: ${_this.name}, hash: ${_this.hash}, magnet: ${_this.magnet}, seeders: ${_this.seeders}, leechers: ${_this.leechers}, size: ${_this.size}, sizeBytes: ${_this.sizeBytes}, sourceSite: ${_this.sourceSite}, quality: ${_this.quality}, matchScore: ${_this.matchScore}, uploader: ${_this.uploader}, date: ${_this.date})';
}


}

/// @nodoc
abstract mixin class $TorrentResultCopyWith<$Res>  {
  factory $TorrentResultCopyWith(TorrentResult value, $Res Function(TorrentResult) _then) = _$TorrentResultCopyWithImpl;
@useResult
$Res call({
 String name, String hash, String magnet, int seeders, int leechers, String size, int sizeBytes, String sourceSite, String quality, double matchScore, String uploader, String date
});




}
/// @nodoc
class _$TorrentResultCopyWithImpl<$Res>
    implements $TorrentResultCopyWith<$Res> {
  _$TorrentResultCopyWithImpl(this._self, this._then);

  final TorrentResult _self;
  final $Res Function(TorrentResult) _then;

/// Create a copy of TorrentResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? hash = null,Object? magnet = null,Object? seeders = null,Object? leechers = null,Object? size = null,Object? sizeBytes = null,Object? sourceSite = null,Object? quality = null,Object? matchScore = null,Object? uploader = null,Object? date = null,}) {
  return _then(TorrentResult(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,hash: null == hash ? _self.hash : hash // ignore: cast_nullable_to_non_nullable
as String,magnet: null == magnet ? _self.magnet : magnet // ignore: cast_nullable_to_non_nullable
as String,seeders: null == seeders ? _self.seeders : seeders // ignore: cast_nullable_to_non_nullable
as int,leechers: null == leechers ? _self.leechers : leechers // ignore: cast_nullable_to_non_nullable
as int,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,sourceSite: null == sourceSite ? _self.sourceSite : sourceSite // ignore: cast_nullable_to_non_nullable
as String,quality: null == quality ? _self.quality : quality // ignore: cast_nullable_to_non_nullable
as String,matchScore: null == matchScore ? _self.matchScore : matchScore // ignore: cast_nullable_to_non_nullable
as double,uploader: null == uploader ? _self.uploader : uploader // ignore: cast_nullable_to_non_nullable
as String,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [TorrentResult].
extension TorrentResultPatterns on TorrentResult {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TorrentResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TorrentResult() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TorrentResult value)  $default,){
final _that = this;
switch (_that) {
case _TorrentResult():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TorrentResult value)?  $default,){
final _that = this;
switch (_that) {
case _TorrentResult() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  String hash,  String magnet,  int seeders,  int leechers,  String size,  int sizeBytes,  String sourceSite,  String quality,  double matchScore,  String uploader,  String date)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TorrentResult() when $default != null:
return $default(_that.name,_that.hash,_that.magnet,_that.seeders,_that.leechers,_that.size,_that.sizeBytes,_that.sourceSite,_that.quality,_that.matchScore,_that.uploader,_that.date);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  String hash,  String magnet,  int seeders,  int leechers,  String size,  int sizeBytes,  String sourceSite,  String quality,  double matchScore,  String uploader,  String date)  $default,) {final _that = this;
switch (_that) {
case _TorrentResult():
return $default(_that.name,_that.hash,_that.magnet,_that.seeders,_that.leechers,_that.size,_that.sizeBytes,_that.sourceSite,_that.quality,_that.matchScore,_that.uploader,_that.date);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  String hash,  String magnet,  int seeders,  int leechers,  String size,  int sizeBytes,  String sourceSite,  String quality,  double matchScore,  String uploader,  String date)?  $default,) {final _that = this;
switch (_that) {
case _TorrentResult() when $default != null:
return $default(_that.name,_that.hash,_that.magnet,_that.seeders,_that.leechers,_that.size,_that.sizeBytes,_that.sourceSite,_that.quality,_that.matchScore,_that.uploader,_that.date);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TorrentResult implements TorrentResult {
  const _TorrentResult({required this.name, required this.hash, required this.magnet, required this.seeders, required this.leechers, required this.size, required this.sizeBytes, required this.sourceSite, required this.quality, required this.matchScore, required this.uploader, required this.date});
  factory _TorrentResult.fromJson(Map<String, dynamic> json) => _$TorrentResultFromJson(json);

@override final  String name;
@override final  String hash;
@override final  String magnet;
@override final  int seeders;
@override final  int leechers;
@override final  String size;
@override final  int sizeBytes;
@override final  String sourceSite;
@override final  String quality;
@override final  double matchScore;
@override final  String uploader;
@override final  String date;

/// Create a copy of TorrentResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TorrentResultCopyWith<_TorrentResult> get copyWith => __$TorrentResultCopyWithImpl<_TorrentResult>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TorrentResultToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TorrentResult&&(identical(other.name, name) || other.name == name)&&(identical(other.hash, hash) || other.hash == hash)&&(identical(other.magnet, magnet) || other.magnet == magnet)&&(identical(other.seeders, seeders) || other.seeders == seeders)&&(identical(other.leechers, leechers) || other.leechers == leechers)&&(identical(other.size, size) || other.size == size)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.sourceSite, sourceSite) || other.sourceSite == sourceSite)&&(identical(other.quality, quality) || other.quality == quality)&&(identical(other.matchScore, matchScore) || other.matchScore == matchScore)&&(identical(other.uploader, uploader) || other.uploader == uploader)&&(identical(other.date, date) || other.date == date));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,hash,magnet,seeders,leechers,size,sizeBytes,sourceSite,quality,matchScore,uploader,date);
}

@override
String toString() {
    return 'TorrentResult(name: $name, hash: $hash, magnet: $magnet, seeders: $seeders, leechers: $leechers, size: $size, sizeBytes: $sizeBytes, sourceSite: $sourceSite, quality: $quality, matchScore: $matchScore, uploader: $uploader, date: $date)';
}


}

/// @nodoc
abstract mixin class _$TorrentResultCopyWith<$Res> implements $TorrentResultCopyWith<$Res> {
  factory _$TorrentResultCopyWith(_TorrentResult value, $Res Function(_TorrentResult) _then) = __$TorrentResultCopyWithImpl;
@override @useResult
$Res call({
 String name, String hash, String magnet, int seeders, int leechers, String size, int sizeBytes, String sourceSite, String quality, double matchScore, String uploader, String date
});




}
/// @nodoc
class __$TorrentResultCopyWithImpl<$Res>
    implements _$TorrentResultCopyWith<$Res> {
  __$TorrentResultCopyWithImpl(this._self, this._then);

  final _TorrentResult _self;
  final $Res Function(_TorrentResult) _then;

/// Create a copy of TorrentResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? hash = null,Object? magnet = null,Object? seeders = null,Object? leechers = null,Object? size = null,Object? sizeBytes = null,Object? sourceSite = null,Object? quality = null,Object? matchScore = null,Object? uploader = null,Object? date = null,}) {
  return _then(_TorrentResult(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,hash: null == hash ? _self.hash : hash // ignore: cast_nullable_to_non_nullable
as String,magnet: null == magnet ? _self.magnet : magnet // ignore: cast_nullable_to_non_nullable
as String,seeders: null == seeders ? _self.seeders : seeders // ignore: cast_nullable_to_non_nullable
as int,leechers: null == leechers ? _self.leechers : leechers // ignore: cast_nullable_to_non_nullable
as int,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,sourceSite: null == sourceSite ? _self.sourceSite : sourceSite // ignore: cast_nullable_to_non_nullable
as String,quality: null == quality ? _self.quality : quality // ignore: cast_nullable_to_non_nullable
as String,matchScore: null == matchScore ? _self.matchScore : matchScore // ignore: cast_nullable_to_non_nullable
as double,uploader: null == uploader ? _self.uploader : uploader // ignore: cast_nullable_to_non_nullable
as String,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$TorrentSearchResponse {

 List<TorrentResult> get filtered; List<TorrentResult> get unfiltered; String get query; String get mediaType; ResolverInfo? get resolver;
/// Create a copy of TorrentSearchResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TorrentSearchResponseCopyWith<TorrentSearchResponse> get copyWith => _$TorrentSearchResponseCopyWithImpl<TorrentSearchResponse>(this as TorrentSearchResponse, _$identity);

  /// Serializes this TorrentSearchResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TorrentSearchResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TorrentSearchResponse&&const DeepCollectionEquality().equals(other.filtered, _this.filtered)&&const DeepCollectionEquality().equals(other.unfiltered, _this.unfiltered)&&(identical(other.query, _this.query) || other.query == _this.query)&&(identical(other.mediaType, _this.mediaType) || other.mediaType == _this.mediaType)&&(identical(other.resolver, _this.resolver) || other.resolver == _this.resolver));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TorrentSearchResponse;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.filtered),const DeepCollectionEquality().hash(_this.unfiltered),_this.query,_this.mediaType,_this.resolver);
}

@override
String toString() {
  final _this = this as TorrentSearchResponse;
  return 'TorrentSearchResponse(filtered: ${_this.filtered}, unfiltered: ${_this.unfiltered}, query: ${_this.query}, mediaType: ${_this.mediaType}, resolver: ${_this.resolver})';
}


}

/// @nodoc
abstract mixin class $TorrentSearchResponseCopyWith<$Res>  {
  factory $TorrentSearchResponseCopyWith(TorrentSearchResponse value, $Res Function(TorrentSearchResponse) _then) = _$TorrentSearchResponseCopyWithImpl;
@useResult
$Res call({
 List<TorrentResult> filtered, List<TorrentResult> unfiltered, String query, String mediaType, ResolverInfo? resolver
});


$ResolverInfoCopyWith<$Res>? get resolver;

}
/// @nodoc
class _$TorrentSearchResponseCopyWithImpl<$Res>
    implements $TorrentSearchResponseCopyWith<$Res> {
  _$TorrentSearchResponseCopyWithImpl(this._self, this._then);

  final TorrentSearchResponse _self;
  final $Res Function(TorrentSearchResponse) _then;

/// Create a copy of TorrentSearchResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? filtered = null,Object? unfiltered = null,Object? query = null,Object? mediaType = null,Object? resolver = freezed,}) {
  return _then(TorrentSearchResponse(
filtered: null == filtered ? _self.filtered : filtered // ignore: cast_nullable_to_non_nullable
as List<TorrentResult>,unfiltered: null == unfiltered ? _self.unfiltered : unfiltered // ignore: cast_nullable_to_non_nullable
as List<TorrentResult>,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,resolver: freezed == resolver ? _self.resolver : resolver // ignore: cast_nullable_to_non_nullable
as ResolverInfo?,
  ));
}
/// Create a copy of TorrentSearchResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ResolverInfoCopyWith<$Res>? get resolver {
    if (_self.resolver == null) {
    return null;
  }

  return $ResolverInfoCopyWith<$Res>(_self.resolver!, (value) {
    return _then(_self.copyWith(resolver: value));
  });
}
}


/// Adds pattern-matching-related methods to [TorrentSearchResponse].
extension TorrentSearchResponsePatterns on TorrentSearchResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TorrentSearchResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TorrentSearchResponse() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TorrentSearchResponse value)  $default,){
final _that = this;
switch (_that) {
case _TorrentSearchResponse():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TorrentSearchResponse value)?  $default,){
final _that = this;
switch (_that) {
case _TorrentSearchResponse() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<TorrentResult> filtered,  List<TorrentResult> unfiltered,  String query,  String mediaType,  ResolverInfo? resolver)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TorrentSearchResponse() when $default != null:
return $default(_that.filtered,_that.unfiltered,_that.query,_that.mediaType,_that.resolver);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<TorrentResult> filtered,  List<TorrentResult> unfiltered,  String query,  String mediaType,  ResolverInfo? resolver)  $default,) {final _that = this;
switch (_that) {
case _TorrentSearchResponse():
return $default(_that.filtered,_that.unfiltered,_that.query,_that.mediaType,_that.resolver);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<TorrentResult> filtered,  List<TorrentResult> unfiltered,  String query,  String mediaType,  ResolverInfo? resolver)?  $default,) {final _that = this;
switch (_that) {
case _TorrentSearchResponse() when $default != null:
return $default(_that.filtered,_that.unfiltered,_that.query,_that.mediaType,_that.resolver);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TorrentSearchResponse implements TorrentSearchResponse {
  const _TorrentSearchResponse({required  List<TorrentResult> filtered, required  List<TorrentResult> unfiltered, required this.query, required this.mediaType, this.resolver}): _filtered = filtered,_unfiltered = unfiltered;
  factory _TorrentSearchResponse.fromJson(Map<String, dynamic> json) => _$TorrentSearchResponseFromJson(json);

 final  List<TorrentResult> _filtered;
@override List<TorrentResult> get filtered {
  if (_filtered is EqualUnmodifiableListView) return _filtered;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_filtered);
}

 final  List<TorrentResult> _unfiltered;
@override List<TorrentResult> get unfiltered {
  if (_unfiltered is EqualUnmodifiableListView) return _unfiltered;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_unfiltered);
}

@override final  String query;
@override final  String mediaType;
@override final  ResolverInfo? resolver;

/// Create a copy of TorrentSearchResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TorrentSearchResponseCopyWith<_TorrentSearchResponse> get copyWith => __$TorrentSearchResponseCopyWithImpl<_TorrentSearchResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TorrentSearchResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TorrentSearchResponse&&const DeepCollectionEquality().equals(other.filtered, _filtered)&&const DeepCollectionEquality().equals(other.unfiltered, _unfiltered)&&(identical(other.query, query) || other.query == query)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.resolver, resolver) || other.resolver == resolver));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_filtered),const DeepCollectionEquality().hash(_unfiltered),query,mediaType,resolver);
}

@override
String toString() {
    return 'TorrentSearchResponse(filtered: $filtered, unfiltered: $unfiltered, query: $query, mediaType: $mediaType, resolver: $resolver)';
}


}

/// @nodoc
abstract mixin class _$TorrentSearchResponseCopyWith<$Res> implements $TorrentSearchResponseCopyWith<$Res> {
  factory _$TorrentSearchResponseCopyWith(_TorrentSearchResponse value, $Res Function(_TorrentSearchResponse) _then) = __$TorrentSearchResponseCopyWithImpl;
@override @useResult
$Res call({
 List<TorrentResult> filtered, List<TorrentResult> unfiltered, String query, String mediaType, ResolverInfo? resolver
});


@override $ResolverInfoCopyWith<$Res>? get resolver;

}
/// @nodoc
class __$TorrentSearchResponseCopyWithImpl<$Res>
    implements _$TorrentSearchResponseCopyWith<$Res> {
  __$TorrentSearchResponseCopyWithImpl(this._self, this._then);

  final _TorrentSearchResponse _self;
  final $Res Function(_TorrentSearchResponse) _then;

/// Create a copy of TorrentSearchResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? filtered = null,Object? unfiltered = null,Object? query = null,Object? mediaType = null,Object? resolver = freezed,}) {
  return _then(_TorrentSearchResponse(
filtered: null == filtered ? _self._filtered : filtered // ignore: cast_nullable_to_non_nullable
as List<TorrentResult>,unfiltered: null == unfiltered ? _self._unfiltered : unfiltered // ignore: cast_nullable_to_non_nullable
as List<TorrentResult>,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,resolver: freezed == resolver ? _self.resolver : resolver // ignore: cast_nullable_to_non_nullable
as ResolverInfo?,
  ));
}

/// Create a copy of TorrentSearchResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ResolverInfoCopyWith<$Res>? get resolver {
    if (_self.resolver == null) {
    return null;
  }

  return $ResolverInfoCopyWith<$Res>(_self.resolver!, (value) {
    return _then(_self.copyWith(resolver: value));
  });
}
}


/// @nodoc
mixin _$ResolverInfo {

 String get id; String get name;
/// Create a copy of ResolverInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResolverInfoCopyWith<ResolverInfo> get copyWith => _$ResolverInfoCopyWithImpl<ResolverInfo>(this as ResolverInfo, _$identity);

  /// Serializes this ResolverInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ResolverInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ResolverInfo&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ResolverInfo;
  return Object.hash(runtimeType,_this.id,_this.name);
}

@override
String toString() {
  final _this = this as ResolverInfo;
  return 'ResolverInfo(id: ${_this.id}, name: ${_this.name})';
}


}

/// @nodoc
abstract mixin class $ResolverInfoCopyWith<$Res>  {
  factory $ResolverInfoCopyWith(ResolverInfo value, $Res Function(ResolverInfo) _then) = _$ResolverInfoCopyWithImpl;
@useResult
$Res call({
 String id, String name
});




}
/// @nodoc
class _$ResolverInfoCopyWithImpl<$Res>
    implements $ResolverInfoCopyWith<$Res> {
  _$ResolverInfoCopyWithImpl(this._self, this._then);

  final ResolverInfo _self;
  final $Res Function(ResolverInfo) _then;

/// Create a copy of ResolverInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,}) {
  return _then(ResolverInfo(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ResolverInfo].
extension ResolverInfoPatterns on ResolverInfo {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ResolverInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ResolverInfo() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ResolverInfo value)  $default,){
final _that = this;
switch (_that) {
case _ResolverInfo():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ResolverInfo value)?  $default,){
final _that = this;
switch (_that) {
case _ResolverInfo() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ResolverInfo() when $default != null:
return $default(_that.id,_that.name);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name)  $default,) {final _that = this;
switch (_that) {
case _ResolverInfo():
return $default(_that.id,_that.name);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name)?  $default,) {final _that = this;
switch (_that) {
case _ResolverInfo() when $default != null:
return $default(_that.id,_that.name);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ResolverInfo implements ResolverInfo {
  const _ResolverInfo({required this.id, required this.name});
  factory _ResolverInfo.fromJson(Map<String, dynamic> json) => _$ResolverInfoFromJson(json);

@override final  String id;
@override final  String name;

/// Create a copy of ResolverInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ResolverInfoCopyWith<_ResolverInfo> get copyWith => __$ResolverInfoCopyWithImpl<_ResolverInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ResolverInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ResolverInfo&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name);
}

@override
String toString() {
    return 'ResolverInfo(id: $id, name: $name)';
}


}

/// @nodoc
abstract mixin class _$ResolverInfoCopyWith<$Res> implements $ResolverInfoCopyWith<$Res> {
  factory _$ResolverInfoCopyWith(_ResolverInfo value, $Res Function(_ResolverInfo) _then) = __$ResolverInfoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name
});




}
/// @nodoc
class __$ResolverInfoCopyWithImpl<$Res>
    implements _$ResolverInfoCopyWith<$Res> {
  __$ResolverInfoCopyWithImpl(this._self, this._then);

  final _ResolverInfo _self;
  final $Res Function(_ResolverInfo) _then;

/// Create a copy of ResolverInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,}) {
  return _then(_ResolverInfo(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$TorrentResolveResponse {

 String get jobId; String get state;
/// Create a copy of TorrentResolveResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TorrentResolveResponseCopyWith<TorrentResolveResponse> get copyWith => _$TorrentResolveResponseCopyWithImpl<TorrentResolveResponse>(this as TorrentResolveResponse, _$identity);

  /// Serializes this TorrentResolveResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TorrentResolveResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TorrentResolveResponse&&(identical(other.jobId, _this.jobId) || other.jobId == _this.jobId)&&(identical(other.state, _this.state) || other.state == _this.state));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TorrentResolveResponse;
  return Object.hash(runtimeType,_this.jobId,_this.state);
}

@override
String toString() {
  final _this = this as TorrentResolveResponse;
  return 'TorrentResolveResponse(jobId: ${_this.jobId}, state: ${_this.state})';
}


}

/// @nodoc
abstract mixin class $TorrentResolveResponseCopyWith<$Res>  {
  factory $TorrentResolveResponseCopyWith(TorrentResolveResponse value, $Res Function(TorrentResolveResponse) _then) = _$TorrentResolveResponseCopyWithImpl;
@useResult
$Res call({
 String jobId, String state
});




}
/// @nodoc
class _$TorrentResolveResponseCopyWithImpl<$Res>
    implements $TorrentResolveResponseCopyWith<$Res> {
  _$TorrentResolveResponseCopyWithImpl(this._self, this._then);

  final TorrentResolveResponse _self;
  final $Res Function(TorrentResolveResponse) _then;

/// Create a copy of TorrentResolveResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? jobId = null,Object? state = null,}) {
  return _then(TorrentResolveResponse(
jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [TorrentResolveResponse].
extension TorrentResolveResponsePatterns on TorrentResolveResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TorrentResolveResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TorrentResolveResponse() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TorrentResolveResponse value)  $default,){
final _that = this;
switch (_that) {
case _TorrentResolveResponse():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TorrentResolveResponse value)?  $default,){
final _that = this;
switch (_that) {
case _TorrentResolveResponse() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String jobId,  String state)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TorrentResolveResponse() when $default != null:
return $default(_that.jobId,_that.state);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String jobId,  String state)  $default,) {final _that = this;
switch (_that) {
case _TorrentResolveResponse():
return $default(_that.jobId,_that.state);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String jobId,  String state)?  $default,) {final _that = this;
switch (_that) {
case _TorrentResolveResponse() when $default != null:
return $default(_that.jobId,_that.state);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TorrentResolveResponse implements TorrentResolveResponse {
  const _TorrentResolveResponse({required this.jobId, required this.state});
  factory _TorrentResolveResponse.fromJson(Map<String, dynamic> json) => _$TorrentResolveResponseFromJson(json);

@override final  String jobId;
@override final  String state;

/// Create a copy of TorrentResolveResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TorrentResolveResponseCopyWith<_TorrentResolveResponse> get copyWith => __$TorrentResolveResponseCopyWithImpl<_TorrentResolveResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TorrentResolveResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TorrentResolveResponse&&(identical(other.jobId, jobId) || other.jobId == jobId)&&(identical(other.state, state) || other.state == state));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,jobId,state);
}

@override
String toString() {
    return 'TorrentResolveResponse(jobId: $jobId, state: $state)';
}


}

/// @nodoc
abstract mixin class _$TorrentResolveResponseCopyWith<$Res> implements $TorrentResolveResponseCopyWith<$Res> {
  factory _$TorrentResolveResponseCopyWith(_TorrentResolveResponse value, $Res Function(_TorrentResolveResponse) _then) = __$TorrentResolveResponseCopyWithImpl;
@override @useResult
$Res call({
 String jobId, String state
});




}
/// @nodoc
class __$TorrentResolveResponseCopyWithImpl<$Res>
    implements _$TorrentResolveResponseCopyWith<$Res> {
  __$TorrentResolveResponseCopyWithImpl(this._self, this._then);

  final _TorrentResolveResponse _self;
  final $Res Function(_TorrentResolveResponse) _then;

/// Create a copy of TorrentResolveResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? jobId = null,Object? state = null,}) {
  return _then(_TorrentResolveResponse(
jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$TorrentStreamResponse {

 String get jobId; String get streamUrl; String? get fileName;
/// Create a copy of TorrentStreamResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TorrentStreamResponseCopyWith<TorrentStreamResponse> get copyWith => _$TorrentStreamResponseCopyWithImpl<TorrentStreamResponse>(this as TorrentStreamResponse, _$identity);

  /// Serializes this TorrentStreamResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TorrentStreamResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TorrentStreamResponse&&(identical(other.jobId, _this.jobId) || other.jobId == _this.jobId)&&(identical(other.streamUrl, _this.streamUrl) || other.streamUrl == _this.streamUrl)&&(identical(other.fileName, _this.fileName) || other.fileName == _this.fileName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TorrentStreamResponse;
  return Object.hash(runtimeType,_this.jobId,_this.streamUrl,_this.fileName);
}

@override
String toString() {
  final _this = this as TorrentStreamResponse;
  return 'TorrentStreamResponse(jobId: ${_this.jobId}, streamUrl: ${_this.streamUrl}, fileName: ${_this.fileName})';
}


}

/// @nodoc
abstract mixin class $TorrentStreamResponseCopyWith<$Res>  {
  factory $TorrentStreamResponseCopyWith(TorrentStreamResponse value, $Res Function(TorrentStreamResponse) _then) = _$TorrentStreamResponseCopyWithImpl;
@useResult
$Res call({
 String jobId, String streamUrl, String? fileName
});




}
/// @nodoc
class _$TorrentStreamResponseCopyWithImpl<$Res>
    implements $TorrentStreamResponseCopyWith<$Res> {
  _$TorrentStreamResponseCopyWithImpl(this._self, this._then);

  final TorrentStreamResponse _self;
  final $Res Function(TorrentStreamResponse) _then;

/// Create a copy of TorrentStreamResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? jobId = null,Object? streamUrl = null,Object? fileName = freezed,}) {
  return _then(TorrentStreamResponse(
jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,streamUrl: null == streamUrl ? _self.streamUrl : streamUrl // ignore: cast_nullable_to_non_nullable
as String,fileName: freezed == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [TorrentStreamResponse].
extension TorrentStreamResponsePatterns on TorrentStreamResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TorrentStreamResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TorrentStreamResponse() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TorrentStreamResponse value)  $default,){
final _that = this;
switch (_that) {
case _TorrentStreamResponse():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TorrentStreamResponse value)?  $default,){
final _that = this;
switch (_that) {
case _TorrentStreamResponse() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String jobId,  String streamUrl,  String? fileName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TorrentStreamResponse() when $default != null:
return $default(_that.jobId,_that.streamUrl,_that.fileName);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String jobId,  String streamUrl,  String? fileName)  $default,) {final _that = this;
switch (_that) {
case _TorrentStreamResponse():
return $default(_that.jobId,_that.streamUrl,_that.fileName);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String jobId,  String streamUrl,  String? fileName)?  $default,) {final _that = this;
switch (_that) {
case _TorrentStreamResponse() when $default != null:
return $default(_that.jobId,_that.streamUrl,_that.fileName);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TorrentStreamResponse implements TorrentStreamResponse {
  const _TorrentStreamResponse({required this.jobId, required this.streamUrl, this.fileName});
  factory _TorrentStreamResponse.fromJson(Map<String, dynamic> json) => _$TorrentStreamResponseFromJson(json);

@override final  String jobId;
@override final  String streamUrl;
@override final  String? fileName;

/// Create a copy of TorrentStreamResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TorrentStreamResponseCopyWith<_TorrentStreamResponse> get copyWith => __$TorrentStreamResponseCopyWithImpl<_TorrentStreamResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TorrentStreamResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TorrentStreamResponse&&(identical(other.jobId, jobId) || other.jobId == jobId)&&(identical(other.streamUrl, streamUrl) || other.streamUrl == streamUrl)&&(identical(other.fileName, fileName) || other.fileName == fileName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,jobId,streamUrl,fileName);
}

@override
String toString() {
    return 'TorrentStreamResponse(jobId: $jobId, streamUrl: $streamUrl, fileName: $fileName)';
}


}

/// @nodoc
abstract mixin class _$TorrentStreamResponseCopyWith<$Res> implements $TorrentStreamResponseCopyWith<$Res> {
  factory _$TorrentStreamResponseCopyWith(_TorrentStreamResponse value, $Res Function(_TorrentStreamResponse) _then) = __$TorrentStreamResponseCopyWithImpl;
@override @useResult
$Res call({
 String jobId, String streamUrl, String? fileName
});




}
/// @nodoc
class __$TorrentStreamResponseCopyWithImpl<$Res>
    implements _$TorrentStreamResponseCopyWith<$Res> {
  __$TorrentStreamResponseCopyWithImpl(this._self, this._then);

  final _TorrentStreamResponse _self;
  final $Res Function(_TorrentStreamResponse) _then;

/// Create a copy of TorrentStreamResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? jobId = null,Object? streamUrl = null,Object? fileName = freezed,}) {
  return _then(_TorrentStreamResponse(
jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,streamUrl: null == streamUrl ? _self.streamUrl : streamUrl // ignore: cast_nullable_to_non_nullable
as String,fileName: freezed == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
