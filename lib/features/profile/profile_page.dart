import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_clock.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/editor_scaffold.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/layout.dart';
import 'couple_profile.dart';

/// Asks who the app is for: as a welcome the first time, as a form afterwards.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.isWelcome = false});

  final bool isWelcome;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final CoupleProfile? _initial = context.read<ProfileStore>().profile;
  late DateTime? _startDate = _initial?.startDate;
  late Person _me = _initial?.me ?? const Person();
  late Person _partner = _initial?.partner ?? const Person();
  bool _hasChanges = false;

  void _change(VoidCallback change) => setState(() {
    change();
    _hasChanges = true;
  });

  Future<void> _pickStartDate() async {
    final today = context.read<AppClock>().now;
    final date = await showDatePicker(
      context: context,
      initialDate: _startDate ?? today,
      firstDate: DateTime(1950),
      lastDate: today,
    );
    if (date != null) _change(() => _startDate = date);
  }

  Future<bool?> _save() async {
    final startDate = _startDate;
    if (startDate == null) {
      context.notify(context.l10n.startDateMissing);
      return null;
    }
    await context.read<ProfileStore>().save(
      CoupleProfile(startDate: startDate, me: _me, partner: _partner),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!widget.isWelcome) {
      return EditorScaffold(
        title: l10n.profile,
        saveLabel: l10n.save,
        hasChanges: () => _hasChanges,
        onSave: _save,
        child: ContentColumn(
          maxWidth: 520,
          child: ListView(
            padding: const .fromLTRB(24, 8, 24, 32),
            children: [_buildForm(context)],
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: ContentColumn(
          maxWidth: 520,
          child: ListView(
            padding: const .symmetric(horizontal: 24, vertical: 48),
            children: [
              Icon(
                Icons.favorite_rounded,
                size: 44,
                color: context.colors.primary,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.welcomeTitle,
                textAlign: .center,
                style: context.texts.headlineMedium?.copyWith(
                  color: context.colors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.welcomeMessage,
                textAlign: .center,
                style: context.texts.bodySmall,
              ),
              const SizedBox(height: 40),
              _buildForm(context),
              const SizedBox(height: 40),
              // Saving makes the app move on to the home page by itself.
              FilledButton(onPressed: _save, child: Text(l10n.welcomeStart)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 36,
      children: [
        _Group(
          title: l10n.startDate,
          children: [
            _ValueRow(
              label: l10n.startDateHint,
              value: switch (_startDate) {
                final date? => l10n.date(date),
                null => null,
              },
              onTap: _pickStartDate,
            ),
          ],
        ),
        _PersonFields(
          title: l10n.you,
          person: _me,
          onChanged: (person) => _change(() => _me = person),
        ),
        _PersonFields(
          title: l10n.partner,
          person: _partner,
          onChanged: (person) => _change(() => _partner = person),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      Text(title, style: context.texts.labelSmall),
      ...children,
    ],
  );
}

class _PersonFields extends StatelessWidget {
  const _PersonFields({
    required this.title,
    required this.person,
    required this.onChanged,
  });

  final String title;
  final Person person;
  final ValueChanged<Person> onChanged;

  void _setName(String name) => onChanged(
    Person(
      name: name.trim(),
      birthday: person.birthday,
      lunarBirthday: person.lunarBirthday,
    ),
  );

  void _setBirthday(DateTime? birthday) => onChanged(
    Person(
      name: person.name,
      birthday: birthday,
      lunarBirthday: person.lunarBirthday,
    ),
  );

  void _setLunarBirthday(LunarDate? birthday) => onChanged(
    Person(
      name: person.name,
      birthday: person.birthday,
      lunarBirthday: birthday,
    ),
  );

  Future<void> _pickBirthday(BuildContext context) async {
    final today = context.read<AppClock>().now;
    final date = await showDatePicker(
      context: context,
      initialDate: person.birthday ?? DateTime(today.year - 25),
      firstDate: DateTime(1920),
      lastDate: today,
    );
    if (date != null) _setBirthday(date);
  }

  Future<void> _pickLunarBirthday(BuildContext context) async {
    final date = await showModalBottomSheet<LunarDate>(
      context: context,
      builder: (_) => _LunarDatePicker(person.lunarBirthday),
    );
    if (date != null) _setLunarBirthday(date);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Group(
      title: title,
      children: [
        TextFormField(
          initialValue: person.name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: l10n.name),
          onChanged: _setName,
        ),
        _ValueRow(
          label: l10n.birthday,
          value: switch (person.birthday) {
            final date? => l10n.date(date),
            null => null,
          },
          onTap: () => _pickBirthday(context),
          onClear: () => _setBirthday(null),
        ),
        _ValueRow(
          label: l10n.lunarBirthday,
          value: person.lunarBirthday?.name,
          onTap: () => _pickLunarBirthday(context),
          onClear: () => _setLunarBirthday(null),
        ),
      ],
    );
  }
}

/// A labelled value that is picked rather than typed.
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;

  /// Null while nothing has been picked.
  final String? value;
  final VoidCallback onTap;

  /// Null if there has to be a value.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    shape: RoundedRectangleBorder(
      borderRadius: .circular(12),
      side: BorderSide(color: context.colors.outlineVariant),
    ),
    title: Text(label, style: context.texts.bodyMedium),
    trailing: Row(
      mainAxisSize: .min,
      children: [
        Text(
          value ?? context.l10n.notSet,
          style: context.texts.bodyMedium?.copyWith(
            color: value == null
                ? context.colors.outline
                : context.colors.primary,
            fontWeight: value == null ? null : .w600,
          ),
        ),
        if (value != null && onClear != null)
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            tooltip: context.l10n.clear,
            onPressed: onClear,
          ),
      ],
    ),
  );
}

/// Two wheels, one for the month and one for the day.
class _LunarDatePicker extends StatefulWidget {
  const _LunarDatePicker(this.initial);

  final LunarDate? initial;

  @override
  State<_LunarDatePicker> createState() => _LunarDatePickerState();
}

class _LunarDatePickerState extends State<_LunarDatePicker> {
  late int _month = widget.initial?.month ?? 1;
  late int _day = widget.initial?.day ?? 1;
  late final _months = FixedExtentScrollController(initialItem: _month - 1);
  late final _days = FixedExtentScrollController(initialItem: _day - 1);

  @override
  void dispose() {
    _months.dispose();
    _days.dispose();
    super.dispose();
  }

  Widget _wheel({
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int number) name,
    required ValueChanged<int> onChanged,
  }) => Expanded(
    child: CupertinoPicker.builder(
      scrollController: controller,
      itemExtent: 44,
      childCount: count,
      onSelectedItemChanged: (index) => onChanged(index + 1),
      itemBuilder: (context, index) => Center(
        child: Text(name(index + 1), style: context.texts.titleMedium),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: .min,
      children: [
        Padding(
          padding: const .fromLTRB(24, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.lunarBirthday,
                  style: context.texts.titleMedium,
                ),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(context, LunarDate(_month, _day)),
                child: Text(context.l10n.done),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 220,
          child: Row(
            children: [
              _wheel(
                controller: _months,
                count: LunarDate.monthsPerYear,
                name: LunarDate.monthName,
                onChanged: (month) => _month = month,
              ),
              _wheel(
                controller: _days,
                count: LunarDate.daysPerMonth,
                name: LunarDate.dayName,
                onChanged: (day) => _day = day,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
