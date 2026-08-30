import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../models/subtitle.dart';

const _methods = MethodChannel('warp/external_player/methods');
const _events = EventChannel('warp/external_player/events');
const mxPlayerApkDownloadUrl =
    'https://dw.uptodown.net/dwn/GsHrKoefIbNDNpWCzeVjplPqNHNO8FKCR4z5-3ARGdKA4QPs0_SBk8IZiqbpCvUSD3-o9O99XwfLAqrMkQQu0XbwjEQLD2pTaME9m6rFeltmhd047Kcj7gISOX4BWifB/nI48RDC1brR1qh5dkIWPlkalZv4nBRWbY737_8r_rSSayqWtyw-A9Kfi3JxptbM_YJOsZENje6om3zI5aVqpU5AHtZkZCC5dq8Dn6KZbxrvb1W08d6Rxc8_TLxETmrYn/PkiGCMIQxbyJ_OXtWieJyv_MRxDJzOx180l-XeBaMo_mhxwiuFIp1EyEyIAlG7G_z9h1J5BqQbNCO6YryYwjPg==/reproductor-mx-3-1-0.apk';

enum ExternalPlayerResultCode { ok, canceled }

class ExternalPlayerResult {
  final ExternalPlayerResultCode code;
  final int? positionMs;
  final int? durationMs;

  const ExternalPlayerResult({
    required this.code,
    this.positionMs,
    this.durationMs,
  });

  factory ExternalPlayerResult.fromMap(Map<dynamic, dynamic> map) {
    final rawCode = map['resultCode']?.toString();
    return ExternalPlayerResult(
      code: rawCode == 'ok'
          ? ExternalPlayerResultCode.ok
          : ExternalPlayerResultCode.canceled,
      positionMs: (map['positionMs'] as num?)?.toInt(),
      durationMs: (map['durationMs'] as num?)?.toInt(),
    );
  }
}

class MxPlayerInstallEvent {
  final String phase;
  final double? progress;
  final int? receivedBytes;
  final int? totalBytes;
  final String? message;

  const MxPlayerInstallEvent({
    required this.phase,
    this.progress,
    this.receivedBytes,
    this.totalBytes,
    this.message,
  });

  factory MxPlayerInstallEvent.fromMap(Map<dynamic, dynamic> map) {
    return MxPlayerInstallEvent(
      phase: map['phase']?.toString() ?? '',
      progress: (map['progress'] as num?)?.toDouble(),
      receivedBytes: (map['receivedBytes'] as num?)?.toInt(),
      totalBytes: (map['totalBytes'] as num?)?.toInt(),
      message: map['message']?.toString(),
    );
  }

  bool get isTerminal =>
      phase == 'installed' || phase == 'failed' || phase == 'cancelled';
}

class ExternalVideoPlayer {
  static const label = 'MX Player';

  static Stream<ExternalPlayerResult> get results {
    if (!Platform.isAndroid) return const Stream.empty();
    return _events
        .receiveBroadcastStream()
        .where((raw) => raw is Map && raw['type']?.toString() == 'result')
        .map(
          (raw) => ExternalPlayerResult.fromMap(raw as Map<dynamic, dynamic>),
        );
  }

  static Stream<MxPlayerInstallEvent> get installEvents {
    if (!Platform.isAndroid) return const Stream.empty();
    return _events
        .receiveBroadcastStream()
        .where((raw) => raw is Map && raw['type']?.toString() == 'mxInstall')
        .map(
          (raw) => MxPlayerInstallEvent.fromMap(raw as Map<dynamic, dynamic>),
        );
  }

  static Future<bool> isInstalled() async {
    if (!Platform.isAndroid) return false;
    return await _methods.invokeMethod<bool>('isMxPlayerInstalled') ?? false;
  }

  static Future<bool> openInstallPage() async {
    if (!Platform.isAndroid) return false;
    return await _methods.invokeMethod<bool>('openMxPlayerInstallPage') ??
        false;
  }

  static Future<bool> downloadAndInstallMxPlayer({
    String apkUrl = mxPlayerApkDownloadUrl,
  }) async {
    if (!Platform.isAndroid) return false;
    return await _methods.invokeMethod<bool>('downloadAndInstallMxPlayer', {
          'url': apkUrl,
        }) ??
        false;
  }

  static Future<bool> cancelMxPlayerDownload() async {
    if (!Platform.isAndroid) return false;
    return await _methods.invokeMethod<bool>('cancelMxPlayerDownload') ?? false;
  }

  static Future<bool> launch({
    required String url,
    String? title,
    int? positionMs,
    List<PreparedSubtitle> subtitles = const [],
  }) async {
    if (!Platform.isAndroid) return false;
    return await _methods.invokeMethod<bool>('launchMxPlayer', {
          'url': url,
          if (title != null && title.isNotEmpty) 'title': title,
          if (positionMs != null && positionMs > 0) 'positionMs': positionMs,
          if (subtitles.isNotEmpty)
            'subtitles': [
              for (final subtitle in subtitles)
                {
                  'url': subtitle.url,
                  'name': subtitle.release.isNotEmpty
                      ? subtitle.release
                      : subtitle.fileName,
                  'fileName': subtitle.fileName,
                  'language': subtitle.language,
                },
            ],
        }) ??
        false;
  }
}

bool shouldUseExternalMxPlayer(String? value) {
  final normalized = value?.toLowerCase() ?? '';
  if (normalized.isEmpty) return false;
  final safeCodec = RegExp(r'\b(h\.?264|x264|avc)\b');
  if (safeCodec.hasMatch(normalized)) return false;
  final riskyCodec = RegExp(
    r'\b(hevc|h\.?265|x265|10[- ]?bit|hdr|dolby[ ._-]?vision|dv|av1)\b',
  );
  return riskyCodec.hasMatch(normalized);
}
