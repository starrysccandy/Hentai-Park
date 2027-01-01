import 'dart:math' as math;

/// Cap both axes even for panoramas cropped into portrait tiles. Reader
/// pages use their own full-resolution path.
const maxCoverEdge = 2048;

(int, int) coverDecodeSize(int width, int height, double requestedScale) {
  final scale = math.min(
    requestedScale,
    math.min(1.0, maxCoverEdge / math.max(width, height)),
  );
  return (
    (width * scale).round().clamp(1, width),
    (height * scale).round().clamp(1, height),
  );
}
