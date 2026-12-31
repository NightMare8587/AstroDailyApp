import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/state/people.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../family/relation.dart';
import 'birth_place_page.dart';
import 'person_cards.dart';
import 'person_header.dart';
import 'person_name_card.dart';
import 'person_save.dart';
import 'person_save_bar.dart';
import 'person_time_note.dart';

/// Add another person, or change [edit]. From Compatibility and the decision flow the birth time is required, as a match
/// needs it; from My family ([family]) it may be unknown and the relation is asked.
class PersonForm extends ConsumerStatefulWidget {
  const PersonForm({super.key, this.saveLabel, this.family = false, this.edit});
  final String? saveLabel;
  final bool family;
  final BirthProfile? edit;
  @override
  ConsumerState<PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends ConsumerState<PersonForm> {
  late final _name = TextEditingController(text: widget.edit?.label);
  final _nameFocus = FocusNode();
  late DateTime? _date = DateTime.tryParse(widget.edit?.birthDate ?? '');
  late TimeOfDay? _time = _parseTime(widget.edit?.birthTime);
  late bool _noTime = widget.edit != null && !widget.edit!.timeKnown;
  late String? _relation = widget.edit?.relation;
  Place? _place; // picked here; an edit keeps the saved place until another is picked
  bool _saving = false;
  String? _error;

  bool get _family => widget.family || widget.edit != null;
  bool get _hasPlace => _place != null || widget.edit != null;
  bool get _needsRelation => widget.family && widget.edit == null;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  static TimeOfDay? _parseTime(String? t) => t == null ? null : TimeOfDay(hour: int.parse(t.substring(0, 2)), minute: int.parse(t.substring(3, 5)));
  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  String _fmtDate(DateTime d, String lang) {
    try {
      return DateFormat('d MMMM y', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return _iso(d);
    }
  }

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
    final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0), helpText: ref.read(settingsProvider).s.birthTime);
    if (t != null) {
      setState(() {
        _time = t;
        _noTime = false;
      });
    }
  }

  Future<void> _pickPlace() async {
    final p = await Navigator.of(context).push<Place>(MaterialPageRoute(builder: (_) => const BirthPlacePage()));
    if (p != null) setState(() => _place = p);
  }

  Future<void> _pickRelation() async {
    final r = await pickRelation(context, ref.read(settingsProvider).s, _relation);
    if (r != null) setState(() => _relation = r.isEmpty ? null : r);
  }

  Future<void> _save() async {
    final s = ref.read(settingsProvider).s;
    final name = _name.text.trim();
    final problem = name.isEmpty
        ? s.personNameMissing
        : name.toLowerCase() == 'me'
            ? s.personNameMe
            : _needsRelation && _relation == null
                ? s.familyRelationMissing
                : _date == null || (!_noTime && _time == null) || !_hasPlace
                    ? s.birthIncomplete
                    : null;
    setState(() {
      _error = problem;
      _saving = problem == null;
    });
    if (problem != null) return;
    final time = _noTime ? null : '${_two(_time!.hour)}:${_two(_time!.minute)}';
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final saved = await savePerson(context, ref.read(apiClientProvider),
          PersonDraft(name: name, date: _iso(_date!), time: time, place: _place, relation: _relation), widget.edit);
      if (saved != null) refreshPeople(container, changedId: saved.id);
      if (!mounted) return;
      if (saved == null) {
        setState(() => _saving = false); // they went back from the Moon sign question: nothing is saved
      } else {
        Navigator.of(context).pop(saved);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is PlaceNeeded
            ? s.familyPickPlaceAgain
            : e is ApiException && e.status == 409
                ? s.familyLimit.replaceAll('{n}', '$maxSavedPeople')
                : s.birthSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final name = _name.text.trim();
    final ready = name.isNotEmpty && _date != null && (_noTime || _time != null) && _hasPlace && (!_needsRelation || _relation != null);
    final relation = PersonPickerCard(
      tapKey: const ValueKey('person-relation'),
      label: _needsRelation ? s.familyRelationAsk : '${s.familyRelationAsk} · ${s.familyRelationOptional}',
      value: relationName(s, _relation),
      hint: s.familyRelationChoose,
      icon: Icons.group_outlined,
      onTap: _saving ? null : _pickRelation,
    );

    return StarryScaffold(
      title: Text(widget.edit == null ? s.personTitle : s.familyEdit),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PersonHeader(name: _name.text, family: _family, ready: ready),
              PersonNameCard(
                  label: s.personTheirName, hint: s.personNameHint, controller: _name, focus: _nameFocus, enabled: !_saving, onChanged: () => setState(() {})),
              if (_family) relation,
              PersonPickerCard(
                  tapKey: const ValueKey('birth-date'), label: s.birthDate, value: _date == null ? null : _fmtDate(_date!, settings.lang),
                  hint: s.pickDate, icon: Icons.cake_outlined, onTap: _saving ? null : _pickDate),
              PersonPickerCard(
                  tapKey: const ValueKey('birth-time'), label: s.birthTime, value: _noTime || _time == null ? null : '${_two(_time!.hour)}:${_two(_time!.minute)}',
                  hint: _noTime ? s.familyTimeNotKnown : s.pickTime, icon: Icons.schedule_rounded, onTap: _saving ? null : _pickTime),
              PersonTimeNote(family: _family, unknown: _noTime, onChanged: _saving ? null : (v) => setState(() => _noTime = v)),
              PersonPickerCard(
                  tapKey: const ValueKey('birth-place'), label: s.birthPlace, value: _place?.label(settings.lang) ?? widget.edit?.placeName,
                  hint: s.pickCityHint, icon: Icons.place_outlined, onTap: _saving ? null : _pickPlace),
              if (!_family) relation, // optional here, so it comes after what a match needs
            ]),
          ),
        ),
        PersonSaveBar(
          label: widget.saveLabel ?? (_family ? s.save : s.seeOurMatch),
          privacy: s.savedPrivately,
          error: _error,
          ready: ready,
          saving: _saving,
          onSave: _save,
        ),
      ]),
    );
  }
}
