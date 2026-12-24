import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where one copy of the content repository lives, and the token that opens it.
@immutable
class RepoConfig {
  const RepoConfig({
    this.token = '',
    this.owner = '',
    this.name = '',
    this.branch = defaultBranch,
  });

  /// Reads the settings stored under [prefix], e.g. `github_token`.
  RepoConfig.load(SharedPreferences prefs, String prefix)
    : this(
        token: prefs.getString('${prefix}_token') ?? '',
        owner: prefs.getString('${prefix}_user') ?? '',
        name: prefs.getString('${prefix}_repo') ?? '',
        branch: prefs.getString('${prefix}_branch') ?? defaultBranch,
      );

  static const defaultBranch = 'main';

  final String token;
  final String owner;
  final String name;
  final String branch;

  bool get isComplete =>
      token.isNotEmpty && owner.isNotEmpty && name.isNotEmpty;

  Future<void> save(SharedPreferences prefs, String prefix) => Future.wait([
    prefs.setString('${prefix}_token', token),
    prefs.setString('${prefix}_user', owner),
    prefs.setString('${prefix}_repo', name),
    prefs.setString('${prefix}_branch', branch),
  ]);

  @override
  bool operator ==(Object other) =>
      other is RepoConfig &&
      other.token == token &&
      other.owner == owner &&
      other.name == name &&
      other.branch == branch;

  @override
  int get hashCode => Object.hash(token, owner, name, branch);
}
