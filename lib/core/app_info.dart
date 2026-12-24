import 'package:package_info_plus/package_info_plus.dart';

/// Identity of the running build, and of the repository its updates come from.
abstract final class AppInfo {
  /// The repository that publishes *the app* — not to be confused with the
  /// content repository each user sets up for themselves.
  static const repository = 'Taboo725/QingSpace';
  static const repositoryUrl = 'https://github.com/$repository';
  static const releasesUrl = '$repositoryUrl/releases';

  /// `1.1.0`, as declared in pubspec.yaml.
  static String get version => _version;
  static var _version = '0.0.0';

  static String get buildNumber => _buildNumber;
  static var _buildNumber = '0';

  /// Reads the version from the platform. Call once, before the app starts.
  static Future<void> load() async {
    final info = await PackageInfo.fromPlatform();
    if (info.version.isNotEmpty) _version = info.version;
    if (info.buildNumber.isNotEmpty) _buildNumber = info.buildNumber;
  }
}
