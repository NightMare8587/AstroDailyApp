import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/models.dart';

import '../../core/state/auth.dart';
import '../../core/state/phone_country.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../legal/legal_web_page.dart';
import 'astrology_choice_page.dart';
import 'data_use_page.dart';
import 'moon_sign_choice_page.dart';
import 'unknown_place.dart';

const _faint = Color(0xFF6F6C99);
const _err = Color(0xFFFF7A93);

enum DobProblem { none, incomplete, future, invalid }

class DobResult {
  const DobResult(this.date, this.problem);
  final DateTime? date;
  final DobProblem problem;
}

/// Reads "DD / MM / YYYY" (or just the digits). Empty input is `incomplete`, not an error shown on its own.
DobResult parseDob(String text, {DateTime? today}) {
  final d = text.replaceAll(RegExp(r'\D'), '');
  if (d.length < 8) return const DobResult(null, DobProblem.incomplete);
  final day = int.parse(d.substring(0, 2)), month = int.parse(d.substring(2, 4)), year = int.parse(d.substring(4, 8));
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return const DobResult(null, DobProblem.invalid); // 31 Feb
  final now = today ?? DateTime.now();
  if (date.isAfter(DateTime(now.year, now.month, now.day))) return const DobResult(null, DobProblem.future);
  if (year < 1900) return const DobResult(null, DobProblem.invalid);
  return DobResult(date, DobProblem.none);
}

String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Turns typed digits into "DD / MM / YYYY" as the person types.
class DobFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue next) {
    final d = next.text.replaceAll(RegExp(r'\D'), '');
    final digits = d.length > 8 ? d.substring(0, 8) : d;
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || i == 4) b.write(' / ');
      b.write(digits[i]);
    }
    final out = b.toString();
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: out.length));
  }
}

/// A typed 12-hour time ("07 : 45" plus AM or PM) as 24-hour "HH:MM", or null when it is not a real time.
String? parseTime12(String text, {required bool pm}) {
  final d = text.replaceAll(RegExp(r'\D'), '');
  if (d.length != 4) return null;
  final h = int.parse(d.substring(0, 2)), m = int.parse(d.substring(2, 4));
  if (h < 1 || h > 12 || m > 59) return null;
  final h24 = (h % 12) + (pm ? 12 : 0);
  return '${h24.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

/// Turns typed digits into "HH : MM" as the person types.
class TimeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue next) {
    final d = next.text.replaceAll(RegExp(r'\D'), '');
    final digits = d.length > 4 ? d.substring(0, 4) : d;
    final out = digits.length <= 2 ? digits : '${digits.substring(0, 2)} : ${digits.substring(2)}';
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: out.length));
  }
}

/// One page after sign-in and consent: first name, last name, date of birth, and an optional gender.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});
  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _deferredSteps = <String>{};

  void _recordStep(String step) {
    if (ref.read(authProvider).user?.consented == true) {
      ref.read(analyticsProvider).event(AnalyticsEvent.setupStep, {'step': step});
    } else {
      _deferredSteps.add(step);
    }
  }

  late final TextEditingController _first;
  late final TextEditingController _last;
  final _dob = TextEditingController();
  final _time = TextEditingController();
  final _placeText = TextEditingController();
  final _fFirst = FocusNode();
  final _fLast = FocusNode();
  final _fDob = FocusNode();
  final _fTime = FocusNode();
  final _fPlace = FocusNode();
  String? _gender;
  bool _pm = false; // AM or PM for the typed time
  bool _unknownTime = false; // "I don't know my birth time"
  bool _firstTouched = false, _lastTouched = false, _dobTouched = false, _timeTouched = false, _tried = false;

  // place of birth: search as you type; the chosen place is what gets saved
  Place? _place;
  Timer? _placeTimer;
  int _placeRequest = 0; // answers from older searches are ignored
  bool _placeLoading = false, _placeError = false;
  List<Place> _placeResults = const [];
  bool _placeSimilar = false; // the results are only spelled like the text

  // "I don't know my birth place": the country and perhaps the state instead
  bool _unknownPlace = false;
  PlaceCountry? _country;
  PlaceState? _state;

  AstrologyKnown? _astrology; // what is picked on the astrology page, kept when they come back from it
  bool _astrologyAnswered = false; // they continued from there: not asked again when saving is retried
  bool _astrologyRecorded = false; // the analytics step counts once
  bool _submitting = false;

  Place? get _birthPlace => _unknownPlace ? (_country == null ? null : approximatePlace(_country!, _state)) : _place;

  @override
  void initState() {
    super.initState();
    _recordStep('birth_details');
    final user = ref.read(authProvider).user;
    // Google's name is a suggestion: the first word is the first name, the rest the last name.
    final parts = (user?.name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    _first = TextEditingController(text: user?.firstName ?? (parts.isEmpty ? '' : parts.first));
    _last = TextEditingController(text: user?.lastName ?? (parts.length > 1 ? parts.sublist(1).join(' ') : ''));
    _gender = user?.gender;
    for (final (node, mark) in [(_fFirst, () => _firstTouched = true), (_fLast, () => _lastTouched = true), (_fDob, () => _dobTouched = true), (_fTime, () => _timeTouched = true)]) {
      node.addListener(() {
        if (!node.hasFocus && mounted) setState(mark);
      });
    }
    for (final c in [_first, _last, _dob, _time]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _placeTimer?.cancel();
    for (final x in [_first, _last, _dob, _time, _placeText]) {
      x.dispose();
    }
    for (final x in [_fFirst, _fLast, _fDob, _fTime, _fPlace]) {
      x.dispose();
    }
    super.dispose();
  }

  bool get _firstOk => _first.text.trim().isNotEmpty;
  bool get _lastOk => _last.text.trim().isNotEmpty;
  DobResult get _dobResult => parseDob(_dob.text);
  String? get _time24 => parseTime12(_time.text, pm: _pm);
  bool get _timeOk => _unknownTime || _time24 != null;
  bool get _ready => _firstOk && _lastOk && _dobResult.date != null && _timeOk && _birthPlace != null;

  void _placeChanged(String text) {
    _placeTimer?.cancel();
    _place = null; // typing again means the earlier choice no longer stands
    final q = text.trim();
    final mine = ++_placeRequest;
    if (q.length < 2) {
      setState(() {
        _placeResults = const [];
        _placeLoading = false;
        _placeError = false;
      });
      return;
    }
    setState(() => _placeLoading = true);
    _placeTimer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final found = await ref.read(apiClientProvider).searchPlaces(q, limit: 4, country: ref.read(searchCountryProvider));
        if (!mounted || mine != _placeRequest) return;
        setState(() {
          _placeResults = found.places;
          _placeSimilar = found.similar;
          _placeLoading = false;
          _placeError = false;
        });
      } catch (_) {
        if (!mounted || mine != _placeRequest) return;
        setState(() {
          _placeResults = const [];
          _placeLoading = false;
          _placeError = true;
        });
      }
    });
  }

  void _pickPlace(Place p) {
    _placeTimer?.cancel();
    _placeRequest++;
    final lang = ref.read(settingsProvider).lang;
    _placeText.text = p.label(lang);
    setState(() {
      _place = p;
      _placeResults = const [];
      _placeLoading = false;
      _placeError = false;
    });
    _fPlace.unfocus();
  }

  Future<void> _pickLang(String code) async {
    if (ref.read(settingsProvider).lang == code) return;
    await ref.read(settingsProvider.notifier).setLang(code);
    if (!mounted) return;
    final place = _place;
    if (place != null) _placeText.text = place.label(ref.read(settingsProvider).lang);
    setState(() {});
  }

  Future<void> _pickDate() async {
    final s = ref.read(settingsProvider).s;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dobResult.date ?? DateTime(2000, 1, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: s.pickBirthDate,
    );
    if (picked != null && mounted) {
      _dob.text = DobFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: '${picked.day.toString().padLeft(2, '0')}${picked.month.toString().padLeft(2, '0')}${picked.year}')).text;
      setState(() => _dobTouched = true);
    }
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (!_ready || _submitting) return;
    _submitting = true;
    try {
      await _save();
    } finally {
      _submitting = false;
    }
  }

  Future<void> _save() async {
    final place = _birthPlace!;
    // Only for someone born outside India, wherever their phone is.
    final askAstrology = place.abroad;
    if (askAstrology && !_astrologyAnswered) {
      if (!_astrologyRecorded) _recordStep('astrology');
      _astrologyRecorded = true;
      final known = await Navigator.of(context).push<AstrologyKnown>(MaterialPageRoute(builder: (_) => AstrologyChoicePage(initial: _astrology, onPicked: (v) => _astrology = v)));
      if (known == null || !mounted) return; // they went back: nothing is saved
      _astrologyAnswered = true;
    }
    final auth = ref.read(authProvider.notifier);
    final dob = isoDate(_dobResult.date!);
    final first = _first.text.trim();
    int? chosenSign;
    if (_unknownTime) {
      // Without a time the Moon may have been in either of two signs that day. Ask the server, and if it is not
      // certain let the person choose (their name's first syllable points to one of them).
      final check = await auth.checkMoonSign(birthDate: dob, place: place, firstName: first);
      if (check == null || !mounted) return; // a failure is shown on this page
      if (check.needsChoice) {
        _recordStep('moon_sign');
        chosenSign = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => MoonSignChoicePage(check: check, birthDate: dob)));
        if (chosenSign == null || !mounted) {
          _astrologyAnswered = false; // they went back: nothing is saved, and that answer can be changed too
          return;
        }
      }
    }
    await auth.saveSetup(
      firstName: first,
      lastName: _last.text.trim(),
      dateOfBirth: dob,
      gender: _gender,
      birthTime: _unknownTime ? null : _time24,
      birthPlace: place,
      astrologyKnown: askAstrology ? _astrology : null,
      moonSign: chosenSign,
      deferredSteps: _deferredSteps,
    );
    // On success the app moves on by itself (the account is now set up).
  }

  /// "14 March 1996": outside India the typed date could be read as month first.
  String? _dobInWords(String lang) {
    final d = _dobResult.date;
    if (d == null) return null;
    try {
      return DateFormat('d MMMM y', lang).format(d);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final abroad = ref.watch(abroadProvider);
    final auth = ref.watch(authProvider);
    final busy = auth.busy;
    final failed = !busy && _tried && auth.problem == AuthProblem.failed;
    final showFirstErr = (_firstTouched || _tried) && !_firstOk;
    final showLastErr = (_lastTouched || _tried) && !_lastOk;
    final dobShown = _dobTouched || _tried;
    final dobErr = !dobShown || _dob.text.isEmpty && !_tried
        ? null
        : switch (_dobResult.problem) {
            DobProblem.none => null,
            DobProblem.incomplete => _dob.text.isEmpty ? null : s.errDobShort,
            DobProblem.future => s.errDobFuture,
            DobProblem.invalid => s.errDobOld,
          };

    Widget langOption(String code, String label) {
      final on = settings.lang == code;
      return Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          key: ValueKey('setup-lang-$code'),
          behavior: HitTestBehavior.opaque,
          onTap: busy ? null : () => _pickLang(code),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(99)),
            child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.muted)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      resizeToAvoidBottomInset: true,
      body: StarryBackground(
        child: SafeArea(
          child: CustomScrollView(slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 22),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          label: s.language,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [langOption('en', 'English'), langOption('hi', 'हिन्दी')]),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // A quiet ? at the top right: what we keep and why. Opening it is optional.
                    Semantics(
                      button: true,
                      label: s.dataUseInfo,
                      child: GestureDetector(
                        key: const ValueKey('setup-info'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DataUsePage())),
                        // The circle is 30 wide; the tappable area around it is 48, the smallest comfortable target.
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: Night.surfaceRaised, shape: BoxShape.circle, border: Border.all(color: Night.line)),
                              child: const Icon(Icons.question_mark_rounded, size: 16, color: Night.muted),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                  const Spacer(), // the same space above and below the form puts it in the middle of the screen
                  Text(s.setupTitle, key: const ValueKey('setup-title'), style: const TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.1)),
                  const SizedBox(height: 6),
                  Text(s.setupSub, style: const TextStyle(fontSize: 13.5, height: 1.55, color: Night.muted)),
                  if (failed) ...[
                    const SizedBox(height: 14),
                    Container(
                      key: const ValueKey('setup-failed'),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                      decoration: BoxDecoration(color: _err.withValues(alpha: .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: _err.withValues(alpha: .4))),
                      child: Text(s.setupFailed, style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFFFD3DB))),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _Field(fieldKey: const ValueKey('setup-first'), label: s.firstName, hint: s.phFirst, controller: _first, focus: _fFirst, enabled: !busy, error: showFirstErr ? s.errFirst : null, capitalize: true, autofillHints: const [AutofillHints.givenName])),
                    const SizedBox(width: 10),
                    Expanded(child: _Field(fieldKey: const ValueKey('setup-last'), label: s.lastName, hint: s.phLast, controller: _last, focus: _fLast, enabled: !busy, error: showLastErr ? s.errLast : null, capitalize: true, autofillHints: const [AutofillHints.familyName])),
                  ]),
                  const SizedBox(height: 11),
                  Builder(builder: (context) {
                    // Side by side on most phones; one under the other on very narrow ones (screens under 340 wide), where the AM / PM switch would squeeze the time. (Not a LayoutBuilder: the page
                    // is measured by its contents, which LayoutBuilder cannot answer.)
                    final dobField = _Field(
                        fieldKey: const ValueKey('setup-dob'),
                        label: s.dob,
                        hint: s.phDob,
                        controller: _dob,
                        focus: _fDob,
                        enabled: !busy,
                        error: dobErr,
                        note: abroad ? _dobInWords(settings.lang) : null,
                        keyboard: TextInputType.number,
                        formatters: [DobFormatter()],
                        trailing: GestureDetector(
                          key: const ValueKey('setup-dob-pick'),
                          behavior: HitTestBehavior.opaque,
                          onTap: busy ? null : _pickDate,
                          child: Semantics(button: true, label: s.pickBirthDate, child: const Padding(padding: EdgeInsets.fromLTRB(6, 12, 0, 12), child: Icon(Icons.calendar_today_outlined, size: 18, color: Color(0xFF8B88B8)))),
                        ),
                      );
                    final timeField = _Field(
                        fieldKey: const ValueKey('setup-time'),
                        label: s.birthTime,
                        hint: s.phTime,
                        controller: _time,
                        focus: _fTime,
                        enabled: !busy && !_unknownTime,
                        error: (_timeTouched || _tried) && !_unknownTime && _time.text.isNotEmpty && _time24 == null ? s.errTime : null,
                        keyboard: TextInputType.number,
                        formatters: [TimeFormatter()],
                        trailing: _AmPm(pm: _pm, am: s.am, pmLabel: s.pm, enabled: !busy && !_unknownTime, onChanged: (v) => setState(() => _pm = v)),
                      );
                    if (MediaQuery.sizeOf(context).width < 340) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [dobField, const SizedBox(height: 11), timeField]);
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: dobField), const SizedBox(width: 10), Expanded(child: timeField)]);
                  }),
                  _Know(boxKey: const ValueKey('setup-time-unknown'), label: s.unknownTime, on: _unknownTime, enabled: !busy, onTap: () => setState(() => _unknownTime = !_unknownTime)),
                  if (_unknownTime)
                    Padding(padding: const EdgeInsets.fromLTRB(2, 8, 2, 0), child: Text(s.unknownTimeHint, key: const ValueKey('setup-unknown-hint'), style: const TextStyle(fontSize: 12.5, height: 1.4, color: _faint))),
                  const SizedBox(height: 11),
                  _Field(
                    fieldKey: const ValueKey('setup-place'),
                    label: s.birthPlace,
                    hint: s.phPlace,
                    controller: _placeText,
                    focus: _fPlace,
                    enabled: !busy && !_unknownPlace,
                    note: !_unknownPlace && _placeResults.isEmpty && !_placeLoading && !_placeError && !(_placeText.text.trim().length >= 2 && _place == null) ? s.placeHint : null,
                    onChanged: _placeChanged,
                    trailing: const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.search_rounded, size: 18, color: Color(0xFF8B88B8))),
                  ),
                  if (!_unknownPlace && _place == null && _placeText.text.trim().length >= 2)
                    _PlaceResults(loading: _placeLoading, error: _placeError, results: _placeResults, lang: ref.watch(settingsProvider).lang, noCity: s.noBirthCity, similar: _placeSimilar ? s.didYouMean : null, searchError: s.searchError, onPick: _pickPlace),
                  // People in India keep the page they know. Someone who ticked it can always untick it.
                  if (abroad || _unknownPlace)
                    _Know(boxKey: const ValueKey('setup-place-unknown'), label: s.unknownPlace, on: _unknownPlace, enabled: !busy, onTap: () => setState(() => _unknownPlace = !_unknownPlace)),
                  if (_unknownPlace) ...[
                    Padding(padding: const EdgeInsets.fromLTRB(2, 8, 2, 11), child: Text(s.unknownPlaceHint, key: const ValueKey('setup-unknown-place-hint'), style: const TextStyle(fontSize: 12.5, height: 1.4, color: _faint))),
                    UnknownPlaceFields(
                      country: _country,
                      state: _state,
                      enabled: !busy,
                      onChanged: (country, state) => setState(() {
                        _country = country;
                        _state = state;
                      }),
                    ),
                  ],
                  const SizedBox(height: 11),
                  _label(s.gender),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final g in const ['female', 'male', 'other'])
                      _Chip(
                        key: ValueKey('gender-$g'),
                        label: switch (g) { 'female' => s.female, 'male' => s.male, _ => s.other },
                        on: _gender == g,
                        enabled: !busy,
                        onTap: () => setState(() => _gender = _gender == g ? null : g), // tap again to clear
                      ),
                  ]),
                  Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 0), child: Text(s.genderHint, style: const TextStyle(fontSize: 12.5, height: 1.4, color: _faint))),
                  const Spacer(),
                  const SizedBox(height: 14),
                  const MetaNote(),
                  const SizedBox(height: 10),
                  PillButton(label: failed ? s.tryAgain : s.continueLabel, saving: busy, savingLabel: s.saving, ready: _ready, onTap: _submit),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: .8, color: Night.muted)),
    );

class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.label,
    required this.hint,
    required this.controller,
    required this.focus,
    required this.enabled,
    this.error,
    this.note,
    this.keyboard,
    this.formatters,
    this.trailing,
    this.capitalize = false,
    this.autofillHints,
    this.onChanged,
  });
  final ValueChanged<String>? onChanged;
  final Key fieldKey;
  final String label, hint;
  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final String? error;
  final String? note;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final Widget? trailing;
  final bool capitalize;
  final List<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(label),
      AnimatedBuilder(
        animation: focus,
        builder: (context, _) => Opacity(
          opacity: enabled ? 1 : .45,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Night.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: error != null ? _err : (focus.hasFocus ? const Color(0xCC8B5CF6) : Night.line)),
              boxShadow: error != null
                  ? [BoxShadow(color: _err.withValues(alpha: .15), spreadRadius: 3)]
                  : (focus.hasFocus ? const [BoxShadow(color: Color(0x338B5CF6), spreadRadius: 3)] : null),
            ),
            child: Row(children: [
              Expanded(
                child: TextField(
                  key: fieldKey,
                  controller: controller,
                  focusNode: focus,
                  enabled: enabled,
                  keyboardType: keyboard,
                  inputFormatters: formatters,
                  textCapitalization: capitalize ? TextCapitalization.words : TextCapitalization.none,
                  autofillHints: autofillHints,
                  onChanged: onChanged,
                  maxLength: formatters == null ? 40 : null,
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                  cursorColor: Night.violet,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: _faint),
                  ),
                ),
              ),
              ?trailing,
            ]),
          ),
        ),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 5, 2, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(margin: const EdgeInsets.only(top: 1), width: 14, height: 14, alignment: Alignment.center, decoration: const BoxDecoration(color: _err, shape: BoxShape.circle), child: const Text('!', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF1A0B14), height: 1))),
            const SizedBox(width: 6),
            Expanded(child: Text(error!, style: const TextStyle(fontSize: 12.5, height: 1.4, color: _err))),
          ]),
        )
      else if (note != null)
        Padding(padding: const EdgeInsets.fromLTRB(2, 5, 2, 0), child: Text(note!, style: const TextStyle(fontSize: 12.5, height: 1.4, color: _faint))),
    ]);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.on, required this.enabled, required this.onTap});
  final String label;
  final bool on, enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: Opacity(
            opacity: enabled ? 1 : .45,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
              child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: on ? Night.night950 : Night.text)),
            ),
          ),
        ),
      );
}

/// Grey and not tappable until the form is valid; then a soft violet. No glow: it should not shout.
class PillButton extends StatelessWidget {
  const PillButton({super.key, this.buttonKey = const ValueKey('setup-continue'), required this.label, required this.saving, required this.savingLabel, required this.ready, required this.onTap});
  final Key buttonKey;
  final String label, savingLabel;
  final bool saving, ready;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = ready || saving;
    return Semantics(
      button: true,
      enabled: ready && !saving,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: (ready && !saving) ? onTap : null,
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? const Color(0x388B5CF6) : Night.surfaceRaised,
            borderRadius: BorderRadius.circular(99),
            border: active ? Border.all(color: const Color(0x8C8B5CF6)) : null,
          ),
          child: saving
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE4DCFF))),
                  const SizedBox(width: 10),
                  Text(savingLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFE4DCFF))),
                ])
              : Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: active ? const Color(0xFFE4DCFF) : _faint)),
        ),
      ),
    );
  }
}

/// AM | PM, the two small pills inside the time field.
class _AmPm extends StatelessWidget {
  const _AmPm({required this.pm, required this.am, required this.pmLabel, required this.enabled, required this.onChanged});
  final bool pm, enabled;
  final String am, pmLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget pill(String text, bool value) {
      final on = pm == value;
      return Semantics(button: true, selected: on, label: text, child: GestureDetector(
        key: ValueKey(value ? 'time-pm' : 'time-am'),
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged(value) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(99)),
          child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.muted)),
        ),
      ));
    }

    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [pill(am, false), pill(pmLabel, true)]),
    );
  }
}

/// The "I don't know my birth time" and "I don't know my birth place" boxes.
class _Know extends StatelessWidget {
  const _Know({required this.boxKey, required this.label, required this.on, required this.enabled, required this.onTap});
  final Key boxKey;
  final String label;
  final bool on, enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        checked: on,
        label: label,
        child: GestureDetector(
          key: boxKey,
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Row(children: [
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(6), border: Border.all(color: on ? Colors.white : const Color(0xFF8B88B8), width: 1.5)),
                child: on ? const Icon(Icons.check_rounded, size: 14, color: Night.night950) : null,
              ),
              const SizedBox(width: 9),
              Flexible(child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: on ? Night.text : Night.muted))),
            ]),
          ),
        ),
      );
}

/// The matching places while typing the place of birth.
class _PlaceResults extends StatelessWidget {
  const _PlaceResults({required this.loading, required this.error, required this.results, required this.lang, required this.noCity, required this.similar, required this.searchError, required this.onPick});
  final bool loading, error;
  final List<Place> results;
  final String lang, noCity, searchError;
  final String? similar; // the line above results that are only spelled like the text
  final ValueChanged<Place> onPick;

  @override
  Widget build(BuildContext context) {
    Widget message(String text, Key key) => Padding(padding: const EdgeInsets.all(12), child: Text(text, key: key, style: const TextStyle(fontSize: 13.5, color: Night.muted, height: 1.4)));
    final Widget body = loading
        ? const Padding(padding: EdgeInsets.all(14), child: Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))))
        : error
            ? message(searchError, const ValueKey('place-error'))
            : results.isEmpty
                ? message(noCity, const ValueKey('place-none'))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (similar != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                        child: Text(similar!, key: const ValueKey('place-similar'), style: const TextStyle(fontSize: 12.5, color: Night.muted)),
                      ),
                    for (var i = 0; i < results.length; i++)
                      InkWell(
                        key: ValueKey('place-${results[i].id}'),
                        onTap: () => onPick(results[i]),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(border: i == results.length - 1 ? null : const Border(bottom: BorderSide(color: Night.line))),
                          child: Row(children: [
                            if (results[i].abroad)
                              // The country is part of the name, and the state below tells namesakes apart. Both may be long.
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(results[i].label(lang), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                  if (results[i].detail() case final detail?) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: _faint)),
                                ]),
                              )
                            else ...[
                              Expanded(child: Text(results[i].nameIn(lang), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
                              const SizedBox(width: 8),
                              Flexible(flex: 0, child: Text(results[i].stateName(lang) ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: _faint))),
                            ],
                          ]),
                        ),
                      ),
                  ]);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(color: Night.surface, border: Border.all(color: Night.line), borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: body,
    );
  }
}

/// Only the time of birth, for someone who left it out when they set up. Saved into the profile they already have.
class BirthTimePage extends ConsumerStatefulWidget {
  const BirthTimePage({super.key, required this.profileId});
  final String profileId;
  @override
  ConsumerState<BirthTimePage> createState() => _BirthTimePageState();
}

class _BirthTimePageState extends ConsumerState<BirthTimePage> {
  final _time = TextEditingController();
  final _focus = FocusNode();
  bool _pm = false, _busy = false, _failed = false, _touched = false;

  @override
  void initState() {
    super.initState();
    _time.addListener(() => setState(() {}));
    _focus.addListener(() {
      if (!_focus.hasFocus && mounted) setState(() => _touched = true);
    });
  }

  @override
  void dispose() {
    _time.dispose();
    _focus.dispose();
    super.dispose();
  }

  String? get _time24 => parseTime12(_time.text, pm: _pm);

  Future<void> _save() async {
    final t = _time24;
    if (t == null || _busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(apiClientProvider).setBirthTime(widget.profileId, t);
      ref.invalidate(profilesProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    return StarryScaffold(
      title: Text(s.addBirthTime, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      body: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_failed)
              Container(
                key: const ValueKey('time-failed'),
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(color: _err.withValues(alpha: .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: _err.withValues(alpha: .4))),
                child: Text(s.setupFailed, style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFFFD3DB))),
              ),
            _Field(
              fieldKey: const ValueKey('time-only'),
              label: s.birthTime,
              hint: s.phTime,
              controller: _time,
              focus: _focus,
              enabled: !_busy,
              error: _touched && _time.text.isNotEmpty && _time24 == null ? s.errTime : null,
              keyboard: TextInputType.number,
              formatters: [TimeFormatter()],
              trailing: _AmPm(pm: _pm, am: s.am, pmLabel: s.pm, enabled: !_busy, onChanged: (v) => setState(() => _pm = v)),
            ),
            const Spacer(),
            PillButton(buttonKey: const ValueKey('time-save'), label: _failed ? s.tryAgain : s.save, saving: _busy, savingLabel: s.saving, ready: _time24 != null, onTap: _save),
          ]),
        ),
    );
  }
}
