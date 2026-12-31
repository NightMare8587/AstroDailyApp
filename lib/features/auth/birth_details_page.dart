import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/state/people.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import 'birth_place_page.dart';
import 'person_form.dart';

/// Date, exact time and place of birth, saved as the person's own profile. With [other] it asks for a name too and
/// saves another person (see [PersonForm]); the saved profile is returned to the page that opened this one.
class BirthDetailsPage extends StatelessWidget {
  const BirthDetailsPage({super.key, this.other = false, this.saveLabel, this.family = false, this.edit, this.ownFirst = false});
  final bool other;
  final String? saveLabel; // the button when [other], if not "See our match"
  final bool family; // opened from My family: the relation is asked and the time may be unknown
  final BirthProfile? edit; // a saved person to change
  final bool ownFirst; // the user's own details, asked before the first family member; returns the saved profile

  @override
  Widget build(BuildContext context) => other ? PersonForm(saveLabel: saveLabel, family: family, edit: edit) : _OwnDetails(ownFirst: ownFirst);
}

class _OwnDetails extends ConsumerStatefulWidget {
  const _OwnDetails({required this.ownFirst});
  final bool ownFirst;
  @override
  ConsumerState<_OwnDetails> createState() => _OwnDetailsState();
}

class _OwnDetailsState extends ConsumerState<_OwnDetails> {
  DateTime? _date;
  TimeOfDay? _time;
  Place? _place;
  bool _saving = false;
  String? _error;

  String _fmtDate(DateTime d, String lang) {
    try {
      return DateFormat('d MMMM y', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(now.year - 30, 1, 1),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: ref.read(settingsProvider).s.birthDate,
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0),
      helpText: ref.read(settingsProvider).s.birthTime,
    );
    if (t != null) setState(() => _time = t);
  }

  Future<void> _pickPlace() async {
    final p = await Navigator.of(context).push<Place>(MaterialPageRoute(builder: (_) => const BirthPlacePage()));
    if (p != null) setState(() => _place = p);
  }

  Future<void> _save() async {
    final s = ref.read(settingsProvider).s;
    if (_date == null || _time == null || _place == null) {
      setState(() => _error = s.birthIncomplete);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final saved = await ref.read(apiClientProvider).createProfile(
            label: 'Me',
            birthDate: '${_date!.year}-${_two(_date!.month)}-${_two(_date!.day)}',
            birthTime: '${_two(_time!.hour)}:${_two(_time!.minute)}',
            placeId: _place!.id,
          );
      refreshPeople(container, changedId: saved.id);
      if (mounted) Navigator.of(context).pop(widget.ownFirst ? saved : null);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = s.birthSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;

    Widget field(Key key, String label, String? value, String hint, VoidCallback onTap, IconData icon) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(16),
            onTap: _saving ? null : onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
              child: Row(children: [
                Icon(icon, size: 20, color: Night.cyan),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: const TextStyle(color: Night.muted, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(value ?? hint, style: TextStyle(fontWeight: FontWeight.w700, color: value == null ? Night.muted : Night.text)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Night.muted),
              ]),
            ),
          ),
        );

    return StarryScaffold(
      title: Text(s.birthTitle),
      body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.ownFirst)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(s.familyOwnFirst, key: const ValueKey('own-first'), style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4)),
              ),
            Text(s.birthHelp, style: const TextStyle(color: Night.muted, height: 1.5)),
            const SizedBox(height: 20),
            field(const ValueKey('birth-date'), s.birthDate, _date == null ? null : _fmtDate(_date!, settings.lang), s.pickDate, _pickDate, Icons.cake_outlined),
            field(const ValueKey('birth-time'), s.birthTime, _time == null ? null : '${_two(_time!.hour)}:${_two(_time!.minute)}', s.pickTime, _pickTime, Icons.schedule_rounded),
            field(const ValueKey('birth-place'), s.birthPlace, _place?.label(settings.lang), s.pickPlace, _pickPlace, Icons.place_outlined),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, key: const ValueKey('birth-error'), style: const TextStyle(color: Night.rose))),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('birth-save'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Night.night950,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                ),
                onPressed: _saving ? null : _save,
                child: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.save, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
        ),
    );
  }
}
