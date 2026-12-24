import '../../core/repo/yaml_store.dart';
import '../../core/utils/dates.dart';
import 'gallery_photo.dart';

/// The pictures listed in `data/gallery.yml`.
class GalleryStore extends YamlStore<GalleryPhoto> {
  GalleryStore(super.repo)
    : super(
        file: 'data/gallery.yml',
        photoDirectory: 'images/gallery',
        noun: 'photo',
        newestFirst: true,
      );

  @override
  GalleryPhoto? decode(Map<Object?, Object?> record) {
    final photo = photoPath(record['url']);
    if (photo == null) return null;
    return GalleryPhoto(
      photo: photo,
      caption: '${record['caption'] ?? ''}',
      date: parseDate(record['date']),
    );
  }

  @override
  Map<String, Object?> encode(GalleryPhoto item) => {
    // Root-relative, as this file has always had it.
    'url': item.photo.startsWith('http') ? item.photo : '/${item.photo}',
    'caption': item.caption,
    'date': item.date?.isoDay,
  };

  @override
  GalleryPhoto withPhoto(GalleryPhoto item, String photo) =>
      GalleryPhoto(photo: photo, caption: item.caption, date: item.date);
}
