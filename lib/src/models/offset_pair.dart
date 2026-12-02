import 'package:flutter/widgets.dart';

/// A utility class carrying both local and global coordinates of a drag event.
class OffsetPair {
  /// Creates an [OffsetPair] holding [local] and [global] coordinates.
  const OffsetPair({required this.local, required this.global});

  /// Offset relative to the gesture target widget's coordinate system.
  final Offset local;

  /// Offset in global logical screen coordinates.
  final Offset global;
}
