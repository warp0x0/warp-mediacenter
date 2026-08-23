import 'dart:convert';

import 'package:flutter/widgets.dart';

class CatalogBrowseRouteExtra {
  const CatalogBrowseRouteExtra({this.returnFocusNode});

  final FocusNode? returnFocusNode;
}

/// Decode the `params` query parameter of a catalog browse route.
///
/// Returns `null` for anything unusable — absent, malformed, or JSON that is
/// not an object. A row whose params cannot be read should browse as the bare
/// list rather than fail to open: that is wrong for a directory-backed row, but
/// it is the same wrongness the row had before params travelled at all, and it
/// beats a crash on a hand-typed or truncated deep link.
Map<String, dynamic>? decodeRouteParams(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map && decoded.isNotEmpty) {
      return decoded.cast<String, dynamic>();
    }
  } on FormatException {
    return null;
  }
  return null;
}
