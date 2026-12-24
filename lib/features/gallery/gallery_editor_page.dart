import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_clock.dart';
import '../../core/l10n.dart';
import '../../core/repo/local_image.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/strings.dart';
import '../../core/widgets/date_chip.dart';
import '../../core/widgets/editor_scaffold.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/image_inbox.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/photo_field.dart';
import 'gallery_photo.dart';
import 'gallery_store.dart';

/// Adds a picture to the gallery or edits one that is there.
class GalleryEditorPage extends StatefulWidget {
  const GalleryEditorPage({super.key, this.photo});

  final GalleryPhoto? photo;

  static Future<void> open(BuildContext context, {GalleryPhoto? photo}) =>
      Navigator.push(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => GalleryEditorPage(photo: photo),
        ),
      );

  @override
  State<GalleryEditorPage> createState() => _GalleryEditorPageState();
}

class _GalleryEditorPageState extends State<GalleryEditorPage> {
  late final TextEditingController _caption;
  late DateTime? _date;
  LocalImage? _upload;

  late final _intake = ImageIntake((images) {
    if (mounted) setState(() => _upload = images.first);
  });

  /// The state of the form as one comparable value.
  Object get _contents => (_caption.text, _date, _upload);
  late final Object _initialContents;

  @override
  void initState() {
    super.initState();
    final photo = widget.photo;
    _caption = TextEditingController(text: photo?.caption);
    _date = photo == null ? context.read<AppClock>().now : photo.date;
    _initialContents = _contents;
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<bool?> _save() async {
    final store = context.read<GalleryStore>();
    final photo = GalleryPhoto(
      photo: widget.photo?.photo ?? '',
      caption: trimBlankLines(_caption.text),
      date: _date,
    );
    if (widget.photo case final old?) {
      await store.replace(old, photo, upload: _upload);
    } else if (_upload != null) {
      await store.add(photo, upload: _upload);
    } else {
      context.notify(context.l10n.photoMissing);
      return null;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isNew = widget.photo == null;
    return EditorScaffold(
      title: isNew ? l10n.newPhoto : l10n.editPhoto,
      saveLabel: l10n.save,
      changes: _caption,
      hasChanges: () => _contents != _initialContents,
      onSave: _save,
      intake: _intake,
      child: ContentColumn(
        child: ListView(
          padding: const .fromLTRB(24, 8, 24, 32),
          children: [
            PhotoField(
              path: widget.photo?.photo,
              picked: _upload,
              intake: _intake,
            ),
            const SizedBox(height: 20),
            Align(
              alignment: .centerLeft,
              child: DateChip(
                date: _date,
                onChanged: (date) => setState(() => _date = date),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _caption,
              minLines: 2,
              maxLines: null,
              style: context.texts.bodyLarge,
              decoration: InputDecoration.collapsed(hintText: l10n.captionHint),
            ),
          ],
        ),
      ),
    );
  }
}
