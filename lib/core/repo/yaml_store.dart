import 'package:flutter/foundation.dart';
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import '../utils/strings.dart';
import 'content_repository.dart';
import 'content_store.dart';
import 'github_host.dart';
import 'local_image.dart';

/// An entry of a [YamlStore]: a dated record that may have a photo.
abstract interface class PhotoRecord {
  DateTime? get date;

  /// Repository path (without a leading slash) or full URL of the photo.
  String? get photo;
}

/// Reads the path of a photo from a data file, where some are written with a
/// slash in front.
String? photoPath(Object? value) =>
    textOrNull(value)?.replaceFirst(RegExp('^/'), '');

/// A [ContentStore] kept as one YAML list, with its photos in a directory.
///
/// The file is edited in place: only the entry being changed is rewritten, so
/// comments, formatting, and fields this app does not know about survive.
abstract class YamlStore<T extends PhotoRecord> extends ContentStore<T> {
  YamlStore(
    super.repo, {
    required this.file,
    required this.photoDirectory,
    required this.noun,
    this.newestFirst = false,
  });

  final String file;
  final String photoDirectory;

  /// What an entry is called in commit messages.
  final String noun;

  /// Whether new entries go to the top of the file rather than the bottom.
  final bool newestFirst;

  /// Reads one entry, or returns null when it is not something to show.
  @protected
  T? decode(Map<Object?, Object?> record);

  /// The fields of [item] by name; a null value means the field is absent.
  @protected
  Map<String, Object?> encode(T item);

  @protected
  T withPhoto(T item, String photo);

  @override
  Future<List<T>> fetch() async {
    final contents = await repo.readText(file);
    return _parse(contents?.text).nonNulls.toList();
  }

  /// Adds [item], along with [upload] as its photo.
  Future<void> add(T item, {LocalImage? upload}) => _edit(
    'Add $noun',
    item,
    upload,
    (yaml, entries, item, _) async {
      final record = {
        for (final MapEntry(:key, :value) in encode(item).entries) key: ?value,
      };
      if (entries.isEmpty) {
        yaml.update([], [record]);
      } else if (newestFirst) {
        yaml.prependToList([], record);
      } else {
        yaml.appendToList([], record);
      }
      return const [];
    },
  );

  /// Replaces [old] with [item], along with [upload] as its new photo.
  Future<void> replace(T old, T item, {LocalImage? upload}) =>
      _edit('Update $noun', item, upload, (yaml, entries, item, tip) async {
        final index = _indexOf(old, entries);
        final (photo, changes) = await _settlePhoto(old, item, entries, tip);
        final before = encode(old);
        final after = encode(photo == null ? item : withPhoto(item, photo));
        for (final MapEntry(:key, :value) in after.entries) {
          if (value == before[key]) continue;
          if (value == null) {
            yaml.remove([index, key]);
          } else {
            yaml.update([index, key], value);
          }
        }
        return changes;
      });

  /// Removes [item] and its photo.
  Future<void> remove(T item) =>
      _edit('Delete $noun', item, null, (yaml, entries, _, _) async {
        yaml.remove([_indexOf(item, entries)]);
        return [if (_owns(item, entries)) FileChange.delete(item.photo!)];
      });

  /// Runs [apply] on the live file and commits it together with [upload].
  Future<void> _edit(
    String message,
    T item,
    LocalImage? upload,
    Future<List<FileChange>> Function(
      YamlEditor yaml,
      List<T?> entries,
      T item,
      RepoSnapshot tip,
    )
    apply,
  ) async {
    final staged = upload == null
        ? null
        : await repo.stage(
            upload,
            directory: photoDirectory,
            date: item.date ?? DateTime.now(),
          );
    final target = staged == null ? item : withPhoto(item, staged.path);

    late String written;
    await repo.commit(message, (tip) async {
      final source = await tip.readText(file) ?? '';
      final yaml = YamlEditor(source);
      final changes = await apply(yaml, _parse(source), target, tip);
      written = yaml.toString();
      return [FileChange.write(file, written), ?staged, ...changes];
    });
    publish(_parse(written).nonNulls);
  }

  /// Decides what happens to [old]'s photo now that it becomes [item].
  ///
  /// Returns the photo's new path if it moves. A photo that was swapped out is
  /// deleted; one that stays is renamed when the date in its name changed.
  Future<(String?, List<FileChange>)> _settlePhoto(
    T old,
    T item,
    List<T?> entries,
    RepoSnapshot tip,
  ) async {
    const unchanged = (null, <FileChange>[]);
    if (!_owns(old, entries)) return unchanged;
    final path = old.photo!;
    if (item.photo != path) return (null, [FileChange.delete(path)]);

    final date = item.date;
    if (date == null) return unchanged;
    final renamed = path.replaceFirst(
      _datePrefix,
      ContentRepository.datePrefix(date),
    );
    if (renamed == path) return unchanged;
    final files = await tip.files;
    final sha = files[path];
    if (sha == null || files.containsKey(renamed)) return unchanged;
    return (renamed, [FileChange.place(renamed, sha), FileChange.delete(path)]);
  }

  static final _datePrefix = RegExp(r'(?<=/)\d{4}\.\d{2}\.\d{2}_(?=[^/]+$)');

  /// Whether [item]'s photo exists for its sake alone, and may go with it.
  bool _owns(T item, List<T?> entries) =>
      (item.photo?.startsWith('$photoDirectory/') ?? false) &&
      entries.where((entry) => entry?.photo == item.photo).length == 1;

  static int _indexOf<T>(T item, List<T?> entries) {
    final index = entries.indexOf(item);
    if (index < 0) throw const StaleContent();
    return index;
  }

  /// One element per entry in the file, null where [decode] made nothing of it.
  ///
  /// Throws a [FormatException] if the file is not a list. Reading that as "no
  /// entries" would make the next write erase all of them.
  List<T?> _parse(String? source) {
    final yaml = loadYaml(source ?? '');
    if (yaml == null) return const [];
    if (yaml is! YamlList) throw FormatException('$file is not a list');
    return [for (final entry in yaml) entry is Map ? decode(entry) : null];
  }
}
