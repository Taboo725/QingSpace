import '../../core/repo/yaml_store.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/strings.dart';
import 'moment.dart';

/// The moments listed in `data/moments.yml`.
class MomentStore extends YamlStore<Moment> {
  MomentStore(super.repo)
    : super(
        file: 'data/moments.yml',
        photoDirectory: 'images/moments',
        noun: 'moment',
      );

  @override
  Moment? decode(Map<Object?, Object?> record) {
    final date = parseDate(record['date']);
    if (date == null) return null;
    return Moment(
      date: date,
      content: '${record['content'] ?? ''}',
      photo: textOrNull(record['image']),
      mood: textOrNull(record['mood']),
    );
  }

  @override
  Map<String, Object?> encode(Moment item) => {
    'date': item.date.isoSecond,
    'content': item.content,
    'image': item.photo,
    'mood': item.mood,
  };

  @override
  Moment withPhoto(Moment item, String photo) => Moment(
    date: item.date,
    content: item.content,
    photo: photo,
    mood: item.mood,
  );
}
