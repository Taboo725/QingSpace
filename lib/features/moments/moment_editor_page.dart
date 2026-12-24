import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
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
import 'moment.dart';
import 'moment_store.dart';

/// Records a new moment or edits an existing one.
class MomentEditorPage extends StatefulWidget {
  const MomentEditorPage({super.key, this.moment});

  final Moment? moment;

  static Future<void> open(BuildContext context, {Moment? moment}) =>
      Navigator.push(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => MomentEditorPage(moment: moment),
        ),
      );

  @override
  State<MomentEditorPage> createState() => _MomentEditorPageState();
}

class _MomentEditorPageState extends State<MomentEditorPage> {
  late final TextEditingController _content;
  late DateTime _date;
  late String? _mood;
  late String? _photo;
  LocalImage? _upload;

  late final _intake = ImageIntake((images) {
    if (mounted) setState(() => _upload = images.first);
  });

  /// The state of the form as one comparable value.
  Object get _contents => (_content.text, _date, _mood, _photo, _upload);
  late final Object _initialContents;

  @override
  void initState() {
    super.initState();
    final moment = widget.moment;
    _content = TextEditingController(text: moment?.content);
    _date =
        moment?.date ??
        context.read<AppClock>().now.copyWith(millisecond: 0, microsecond: 0);
    _mood = moment == null ? '😊' : moment.mood;
    _photo = moment?.photo;
    _initialContents = _contents;
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (time == null) return;
    setState(
      () => _date = _date.copyWith(hour: time.hour, minute: time.minute),
    );
  }

  Future<void> _pickMood() async {
    final mood = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _MoodPicker(),
    );
    if (mood != null) setState(() => _mood = mood);
  }

  Future<bool?> _save() async {
    final moment = Moment(
      date: _date,
      content: trimBlankLines(_content.text),
      photo: _photo,
      mood: _mood,
    );
    if (moment.content.isEmpty && moment.photo == null && _upload == null) {
      context.notify(context.l10n.momentEmpty);
      return null;
    }
    final store = context.read<MomentStore>();
    if (widget.moment case final old?) {
      await store.replace(old, moment, upload: _upload);
    } else {
      await store.add(moment, upload: _upload);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isNew = widget.moment == null;
    return EditorScaffold(
      title: isNew ? l10n.newMoment : l10n.editMoment,
      saveLabel: isNew ? l10n.publish : l10n.save,
      changes: _content,
      hasChanges: () => _contents != _initialContents,
      onSave: _save,
      intake: _intake,
      child: ContentColumn(
        child: ListView(
          padding: const .fromLTRB(24, 8, 24, 32),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                DateChip(
                  date: _date,
                  onChanged: (date) => setState(() => _date = date),
                ),
                ActionChip(
                  avatar: const Icon(Icons.schedule_rounded, size: 16),
                  label: Text(TimeOfDay.fromDateTime(_date).format(context)),
                  onPressed: _pickTime,
                ),
                if (_mood case final mood?)
                  InputChip(
                    label: Text(mood),
                    tooltip: l10n.mood,
                    onPressed: _pickMood,
                    onDeleted: () => setState(() => _mood = null),
                  )
                else
                  ActionChip(
                    avatar: const Icon(Icons.add_reaction_outlined, size: 16),
                    label: Text(l10n.mood),
                    onPressed: _pickMood,
                  ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _content,
              autofocus: isNew,
              minLines: 4,
              maxLines: null,
              style: context.texts.bodyLarge,
              decoration: InputDecoration.collapsed(hintText: l10n.momentHint),
            ),
            const SizedBox(height: 20),
            PhotoField(
              path: _photo,
              picked: _upload,
              intake: _intake,
              onRemoved: () => setState(() {
                _photo = null;
                _upload = null;
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodPicker extends StatelessWidget {
  const _MoodPicker();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return EmojiPicker(
      onEmojiSelected: (_, emoji) => Navigator.pop(context, emoji.emoji),
      config: Config(
        height: 320,
        locale: Localizations.localeOf(context),
        emojiViewConfig: EmojiViewConfig(
          columns: context.isCompact ? 8 : 14,
          backgroundColor: Colors.transparent,
        ),
        categoryViewConfig: CategoryViewConfig(
          initCategory: .SMILEYS,
          backgroundColor: Colors.transparent,
          indicatorColor: colors.primary,
          iconColorSelected: colors.primary,
        ),
        bottomActionBarConfig: const BottomActionBarConfig(enabled: false),
      ),
    );
  }
}
