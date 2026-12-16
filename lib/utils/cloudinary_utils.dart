// Cloudinary image delivery URL optimization utilities.

/// Optimizes a Cloudinary delivery URL by inserting automatic format, quality,
/// and responsive width limiting transformations (`f_auto,q_auto,w_$width,c_limit/`)
/// right after `/upload/`.
///
/// Non-Cloudinary URLs, non-image Cloudinary URLs (`/video/upload/`, `/raw/upload/`),
/// and URLs that already contain Cloudinary delivery transformations right after
/// `/upload/` are returned unchanged.
///
/// Pass [format] = `'jpg'` when fetching bytes for PDF generators that require
/// JPEG/PNG rather than WebP/AVIF.
String optimizeCloudinaryUrl(
  String url, {
  int width = 800,
  String format = 'auto',
}) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return trimmed;
  if (!trimmed.contains('res.cloudinary.com') || !trimmed.contains('/upload/')) {
    return trimmed;
  }

  // Only transform image delivery URLs (leave video/raw delivery URLs untouched).
  if (trimmed.contains('/video/upload/') || trimmed.contains('/raw/upload/')) {
    return trimmed;
  }

  final uploadIndex = trimmed.indexOf('/upload/');
  final afterUpload = trimmed.substring(uploadIndex + '/upload/'.length);
  final firstSegment = afterUpload.split('/').first;

  // Avoid double-inserting if transformations (e.g. f_auto, q_auto, fl_attachment)
  // are already present right after /upload/.
  if (firstSegment.contains('f_auto') ||
      firstSegment.contains('q_auto') ||
      firstSegment.contains('f_jpg') ||
      firstSegment.contains('fl_attachment') ||
      trimmed.contains('/upload/f_')) {
    return trimmed;
  }

  final transform = 'f_$format,q_auto,w_$width,c_limit/';
  return trimmed.replaceFirst('/upload/', '/upload/$transform');
}
