/// Unsigned Cloudinary upload configuration and display URL helper.
/// Never store a Cloudinary API secret in the client app.
abstract final class CloudinaryConfig {
  static const String cloudName = 'mrhsawpr';
  static const String uploadPreset = 'glowup_unsigned';

  static Uri get uploadUri => Uri.parse(
    'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
  );

  /// Inserts Cloudinary delivery transformations (`w_<width>,q_auto,f_auto`)
  /// at display time without modifying stored Firestore URLs.
  static String optimizedUrl(String url, {int width = 800}) {
    const marker = '/image/upload/';
    final idx = url.indexOf(marker);
    if (idx == -1) return url;
    final prefix = url.substring(0, idx + marker.length);
    final rest = url.substring(idx + marker.length);
    if (rest.startsWith('w_') || rest.startsWith('q_') || rest.startsWith('f_')) {
      return url;
    }
    return '${prefix}w_$width,q_auto,f_auto/$rest';
  }
}
