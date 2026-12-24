import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/strings.dart';
import '../../profile/couple_profile.dart';
import '../post.dart';

/// The less frequently needed properties of a post, in a side panel.
class PostDetailsPanel extends StatefulWidget {
  const PostDetailsPanel({
    super.key,
    required this.post,
    required this.onChanged,
  });

  final Post post;

  /// Called with the frontmatter keys to change. An empty value removes a key.
  final ValueChanged<Map<String, Object?>> onChanged;

  @override
  State<PostDetailsPanel> createState() => _PostDetailsPanelState();
}

class _PostDetailsPanelState extends State<PostDetailsPanel> {
  /// Custom fields to show, including new ones that have no value yet.
  late final _fields = {...widget.post.customFields};

  Future<void> _addField() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _FieldNameDialog(),
    );
    if (name != null) setState(() => _fields.add(name));
  }

  void _removeField(String name) {
    setState(() => _fields.remove(name));
    widget.onChanged({name: null});
  }

  @override
  Widget build(BuildContext context) {
    final PostDetailsPanel(:post, :onChanged) = widget;
    final l10n = context.l10n;
    final profile = context.watch<ProfileStore>().profile;
    final names = {?profile?.me.name, ?profile?.partner.name, ...post.authors}
      ..remove('');

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const .all(24),
          children: [
            Text(l10n.postDetails, style: context.texts.titleLarge),
            if (names.isNotEmpty)
              _Section(
                l10n.author,
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final name in names)
                      FilterChip(
                        label: Text(name),
                        selected: post.authors.contains(name),
                        onSelected: (isSelected) => onChanged({
                          'author': [
                            for (final other in names)
                              if (other == name
                                  ? isSelected
                                  : post.authors.contains(other))
                                other,
                          ],
                        }),
                      ),
                  ],
                ),
              ),
            _Section(
              l10n.tags,
              _TagEditor(
                tags: post.tags,
                onChanged: (tags) => onChanged({'tags': tags}),
              ),
            ),
            _Section(
              l10n.summary,
              TextFormField(
                initialValue: post.abstract,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(hintText: l10n.summaryHint),
                onChanged: (text) => onChanged({'abstract': text.trim()}),
              ),
            ),
            _Section(
              l10n.postNumber,
              TextFormField(
                initialValue: post.id?.toString(),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(hintText: l10n.postNumberHint),
                onChanged: (text) => onChanged({'id': int.tryParse(text)}),
              ),
            ),
            _Section(
              l10n.customFields,
              Column(
                spacing: 12,
                crossAxisAlignment: .start,
                children: [
                  for (final name in _fields)
                    _CustomField(
                      name: name,
                      value: post.meta[name],
                      onChanged: (text) => onChanged({name: text}),
                      onRemoved: () => _removeField(name),
                    ),
                  TextButton.icon(
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(l10n.addField),
                    onPressed: _addField,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.child);

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .only(top: 28),
    child: Column(
      spacing: 12,
      crossAxisAlignment: .stretch,
      children: [
        Text(title, style: context.texts.labelSmall),
        child,
      ],
    ),
  );
}

class _CustomField extends StatelessWidget {
  _CustomField({
    required this.name,
    required this.value,
    required this.onChanged,
    required this.onRemoved,
  }) : super(key: ValueKey(name));

  final String name;
  final Object? value;
  final ValueChanged<String> onChanged;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return TextFormField(
      initialValue: value is List ? value.join(', ') : '${value ?? ''}',
      // Lists and the like can be seen but not changed: typing into this would
      // turn them into plain text.
      readOnly: value != null && value is! String,
      minLines: 1,
      maxLines: 5,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: name,
        suffixIcon: IconButton(
          icon: const Icon(Icons.close_rounded, size: 18),
          tooltip: context.l10n.delete,
          onPressed: onRemoved,
        ),
      ),
    );
  }
}

class _TagEditor extends StatefulWidget {
  const _TagEditor({required this.tags, required this.onChanged});

  final List<String> tags;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // What was typed counts, even if it was never confirmed.
    _focus.addListener(() {
      if (!_focus.hasFocus) _add();
    });
  }

  @override
  void dispose() {
    // Nor when the panel is closed halfway through — but this is no time to
    // make anything rebuild.
    final (tags, onChanged) = (_allTags, widget.onChanged);
    if (tags.length > widget.tags.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onChanged(tags));
    }
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// The tags of the post, and those being typed.
  List<String> get _allTags =>
      {...widget.tags, ...splitList(_input.text)}.toList();

  void _add() {
    if (_input.text.isEmpty) return;
    widget.onChanged(_allTags);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    crossAxisAlignment: .start,
    children: [
      if (widget.tags.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tag in widget.tags)
              InputChip(
                label: Text(tag),
                onDeleted: () => widget.onChanged([
                  for (final other in widget.tags)
                    if (other != tag) other,
                ]),
              ),
          ],
        ),
      TextField(
        controller: _input,
        focusNode: _focus,
        onEditingComplete: _add, // which keeps the focus, for the next one
        decoration: InputDecoration(
          hintText: context.l10n.addTag,
          suffixIcon: IconButton(
            icon: const Icon(Icons.add_rounded, size: 18),
            tooltip: context.l10n.addTag,
            onPressed: _add,
          ),
        ),
      ),
    ],
  );
}

class _FieldNameDialog extends StatefulWidget {
  const _FieldNameDialog();

  @override
  State<_FieldNameDialog> createState() => _FieldNameDialogState();
}

class _FieldNameDialogState extends State<_FieldNameDialog> {
  final _name = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    if (Post.isCustomField(name)) {
      Navigator.pop(context, name);
    } else {
      setState(() => _error = context.l10n.fieldNameTaken);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.l10n.addField),
    content: TextField(
      controller: _name,
      autofocus: true,
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        hintText: context.l10n.fieldNameHint,
        errorText: _error,
        errorMaxLines: 3,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(context.l10n.done)),
    ],
  );
}
