import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../chart/match_pair_circles.dart';
import '../me/city_picker.dart';

/// Date, exact time and place of birth, saved as the person's own profile. With [other] it asks for a name too and
/// saves another person (to match with); the saved profile is returned to the page that opened this one.
class BirthDetailsPage extends ConsumerStatefulWidget {
  const BirthDetailsPage({super.key, this.other = false});
  final bool other;
  @override
  ConsumerState<BirthDetailsPage> createState() => _BirthDetailsPageState();
}

class _BirthDetailsPageState extends ConsumerState<BirthDetailsPage> {
  DateTime? _date;
  TimeOfDay? _time;
  Place? _place;
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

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
    final p = await Navigator.of(context).push<Place>(MaterialPageRoute(builder: (_) => const _BirthPlacePage()));
    if (p != null) setState(() => _place = p);
  }

  Future<void> _save() async {
    final s = ref.read(settingsProvider).s;
    final name = _name.text.trim();
    if (widget.other && name.isEmpty) {
      setState(() => _error = s.personNameMissing);
      return;
    }
    if (widget.other && name.toLowerCase() == 'me') {
      setState(() => _error = s.personNameMe);
      return;
    }
    if (_date == null || _time == null || _place == null) {
      setState(() => _error = s.birthIncomplete);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(apiClientProvider).createProfile(
            label: widget.other ? name : 'Me',
            birthDate: '${_date!.year}-${_two(_date!.month)}-${_two(_date!.day)}',
            birthTime: '${_two(_time!.hour)}:${_two(_time!.minute)}',
            placeId: _place!.id,
          );
      ref.invalidate(profilesProvider);
      if (mounted) Navigator.of(context).pop(widget.other ? saved : null);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = s.birthSaveFailed;
        });
      }
    }
  }

  String? _firstLetter(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final first = trimmed.characters.first;
    final code = first.codeUnitAt(0);
    // Uppercase ASCII letters cleanly while leaving Devanagari / emoji grapheme clusters intact.
    if (first.length == 1 && code >= 97 && code <= 122) {
      return first.toUpperCase();
    }
    return first;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;

    if (widget.other) {
      return _buildOther(context, settings, s);
    }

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

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(widget.other ? s.personTitle : s.birthTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!widget.other) ...[
              Text(s.birthHelp, style: const TextStyle(color: Night.muted, height: 1.5)),
              const SizedBox(height: 20),
            ] else
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: TextField(
                  key: const ValueKey('person-name'),
                  controller: _name,
                  enabled: !_saving,
                  maxLength: 40,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: s.personName, counterText: ''),
                ),
              ),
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
      ),
    );
  }

  Widget _buildOther(BuildContext context, Settings settings, Strings s) {
    final profiles = ref.watch(profilesProvider).value ?? const <BirthProfile>[];
    final me = primaryProfile(profiles);
    final int? rawSign = me?.moonSign ??
        (me != null && me.timeKnown
            ? ref.watch(kundliProvider(me.id)).value?.planet('Moon').sign.number
            : null) ??
        settings.rashi;
    final mySign = (rawSign != null && rawSign >= 1 && rawSign <= 12) ? rawSign : null;
    final trimmedName = _name.text.trim();
    final nameFilled = trimmedName.isNotEmpty;
    final ready = nameFilled && _date != null && _time != null && _place != null;
    final canTapSave = !_saving;

    Widget statusCard({
      required bool filled,
      required IconData icon,
      required Widget content,
      Key? key,
      VoidCallback? onTap,
    }) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Night.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: filled ? Night.teal : Night.line, width: filled ? 1.2 : 1),
            ),
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(16),
              onTap: _saving ? null : onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: filled ? Night.teal : Night.cyan),
                    const SizedBox(width: 12),
                    Expanded(child: content),
                    const SizedBox(width: 8),
                    Icon(
                      filled ? Icons.check_rounded : Icons.chevron_right_rounded,
                      size: 20,
                      color: filled ? Night.teal : Night.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    Widget pickerCard({
      required Key key,
      required String label,
      required String? value,
      required String hint,
      required VoidCallback onTap,
      required IconData icon,
    }) {
      final filled = value != null;
      return statusCard(
        key: key,
        filled: filled,
        icon: icon,
        onTap: onTap,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Night.muted, fontSize: 12)),
            const SizedBox(height: 2),
            Text(
              value ?? hint,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: filled ? Night.text : Night.muted,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(s.personTitle),
      ),
      body: StarryBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 4),
                      MatchPairCircles(
                        mySign: mySign,
                        themInitial: _firstLetter(_name.text),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        ready ? s.addPersonReady(trimmedName) : s.addPersonLead,
                        key: const ValueKey('add-person-lead'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13.5, color: Night.muted, height: 1.35),
                      ),
                      const SizedBox(height: 18),
                      statusCard(
                        filled: nameFilled,
                        icon: Icons.person_outline_rounded,
                        onTap: () => _nameFocus.requestFocus(),
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.personTheirName, style: const TextStyle(color: Night.muted, fontSize: 12)),
                            const SizedBox(height: 2),
                            TextField(
                              key: const ValueKey('person-name'),
                              controller: _name,
                              focusNode: _nameFocus,
                              enabled: !_saving,
                              maxLength: 40,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Night.text,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                hintText: s.personNameHint,
                                hintStyle: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Night.muted,
                                ),
                                counterText: '',
                              ),
                            ),
                          ],
                        ),
                      ),
                      pickerCard(
                        key: const ValueKey('birth-date'),
                        label: s.birthDate,
                        value: _date == null ? null : _fmtDate(_date!, settings.lang),
                        hint: s.pickDate,
                        onTap: _pickDate,
                        icon: Icons.cake_outlined,
                      ),
                      pickerCard(
                        key: const ValueKey('birth-time'),
                        label: s.birthTime,
                        value: _time == null ? null : '${_two(_time!.hour)}:${_two(_time!.minute)}',
                        hint: s.pickTime,
                        onTap: _pickTime,
                        icon: Icons.schedule_rounded,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                        child: Text(
                          s.timeBirthHint,
                          style: const TextStyle(fontSize: 12.5, color: Night.muted, height: 1.35),
                        ),
                      ),
                      pickerCard(
                        key: const ValueKey('birth-place'),
                        label: s.birthPlace,
                        value: _place?.label(settings.lang),
                        hint: s.pickCityHint,
                        onTap: _pickPlace,
                        icon: Icons.place_outlined,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _error!,
                          key: const ValueKey('birth-error'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Night.rose),
                        ),
                      ),
                    Text(
                      s.savedPrivately,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, color: Night.muted, height: 1.3),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                        clipBehavior: Clip.antiAlias,
                        child: Ink(
                          decoration: BoxDecoration(
                            gradient: ready ? Night.glowDeep : null,
                            color: ready ? null : Night.surfaceRaised,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: InkWell(
                            key: const ValueKey('birth-save'),
                            onTap: canTapSave ? _save : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                              child: Center(
                                child: _saving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Text(
                                        s.seeOurMatch,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: ready ? Colors.white : Night.muted,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The city search again, but it returns the place instead of saving it as the home city.
class _BirthPlacePage extends ConsumerWidget {
  const _BirthPlacePage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.birthPlace)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: CityPicker(showTitle: false, onPicked: (p) => Navigator.of(context).pop(p)),
        ),
      ),
    );
  }
}
