import 'package:url_launcher/url_launcher.dart';

class ReleaseDownloaderWeb {
  static Future<void> downloadUrl(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.platformDefault,
      webOnlyWindowName: '_blank',
    );
    if (!ok) throw Exception('Tidak bisa membuka link download');
  }
}
