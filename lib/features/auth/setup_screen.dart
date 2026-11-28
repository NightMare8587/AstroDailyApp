import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';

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

/// One page after sign-in and consent: first name, last name, date of birth, and an optional gender.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});
  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  late final TextEditingController _first;
  late final TextEditingController _last;
  final _dob = TextEditingController();
  final _fFirst = FocusNode();
  final _fLast = FocusNode();
  final _fDob = FocusNode();
  String? _gender;
  bool _firstTouched = false, _lastTouched = false, _dobTouched = false, _tried = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    // Google's name is a suggestion: the first word is the first name, the rest the last name.
    final parts = (user?.name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    _first = TextEditingController(text: user?.firstName ?? (parts.isEmpty ? '' : parts.first));
    _last = TextEditingController(text: user?.lastName ?? (parts.length > 1 ? parts.sublist(1).join(' ') : ''));
    _gender = user?.gender;
    for (final (node, mark) in [(_fFirst, () => _firstTouched = true), (_fLast, () => _lastTouched = true), (_fDob, () => _dobTouched = true)]) {
      node.addListener(() {
        if (!node.hasFocus && mounted) setState(mark);
      });
    }
    for (final c in [_first, _last, _dob]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final x in [_first, _last, _dob]) {
      x.dispose();
    }
    for (final x in [_fFirst, _fLast, _fDob]) {
      x.dispose();
    }
    super.dispose();
  }

  bool get _firstOk => _first.text.trim().isNotEmpty;
  bool get _lastOk => _last.text.trim().isNotEmpty;
  DobResult get _dobResult => parseDob(_dob.text);
  bool get _ready => _firstOk && _lastOk && _dobResult.date != null;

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
    if (picked != null) {
      _dob.text = DobFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: '${picked.day.toString().padLeft(2, '0')}${picked.month.toString().padLeft(2, '0')}${picked.year}')).text;
      setState(() => _dobTouched = true);
    }
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (!_ready) return;
    await ref.read(authProvider.notifier).saveSetup(
          firstName: _first.text.trim(),
          lastName: _last.text.trim(),
          dateOfBirth: isoDate(_dobResult.date!),
          gender: _gender,
        );
    // On success the app moves on by itself (the account is now set up).
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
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
    final underButton = _ready ? null : (_firstOk && _lastOk ? s.needDob : s.needAll);

    return Scaffold(
      backgroundColor: Night.night950,
      resizeToAvoidBottomInset: true,
      body: StarryBackground(
        child: SafeArea(
          child: CustomScrollView(slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 34, 24, 22),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.setupTitle, key: const ValueKey('setup-title'), style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.1)),
                  const SizedBox(height: 6),
                  Text(s.setupSub, style: const TextStyle(fontSize: 11.5, height: 1.55, color: Night.muted)),
                  if (failed) ...[
                    const SizedBox(height: 14),
                    Container(
                      key: const ValueKey('setup-failed'),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                      decoration: BoxDecoration(color: _err.withValues(alpha: .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: _err.withValues(alpha: .4))),
                      child: Text(s.setupFailed, style: const TextStyle(fontSize: 11, height: 1.45, color: Color(0xFFFFD3DB))),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _Field(fieldKey: const ValueKey('setup-first'), label: s.firstName, hint: s.phFirst, controller: _first, focus: _fFirst, enabled: !busy, error: showFirstErr ? s.errFirst : null, capitalize: true, autofillHints: const [AutofillHints.givenName])),
                    const SizedBox(width: 10),
                    Expanded(child: _Field(fieldKey: const ValueKey('setup-last'), label: s.lastName, hint: s.phLast, controller: _last, focus: _fLast, enabled: !busy, error: showLastErr ? s.errLast : null, capitalize: true, autofillHints: const [AutofillHints.familyName])),
                  ]),
                  const SizedBox(height: 11),
                  _Field(
                    fieldKey: const ValueKey('setup-dob'),
                    label: s.dob,
                    hint: s.phDob,
                    controller: _dob,
                    focus: _fDob,
                    enabled: !busy,
                    error: dobErr,
                    note: s.dobHint,
                    keyboard: TextInputType.number,
                    formatters: [DobFormatter()],
                    trailing: GestureDetector(
                      key: const ValueKey('setup-dob-pick'),
                      behavior: HitTestBehavior.opaque,
                      onTap: busy ? null : _pickDate,
                      child: const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.calendar_today_outlined, size: 16, color: Color(0xFF8B88B8))),
                    ),
                  ),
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
                  Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 0), child: Text(s.genderHint, style: const TextStyle(fontSize: 10.5, height: 1.4, color: _faint))),
                  const Spacer(),
                  const SizedBox(height: 18),
                  _ContinueButton(label: failed ? s.tryAgain : s.continueLabel, saving: busy, savingLabel: s.saving, ready: _ready, onTap: _submit),
                  if (underButton != null && !busy)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Center(child: Text(underButton, key: const ValueKey('setup-missing'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, height: 1.4, color: _faint))),
                    ),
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
      child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, letterSpacing: .8, color: Night.muted)),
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
  });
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
            height: 42,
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
                  maxLength: formatters == null ? 40 : null,
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                  cursorColor: Night.violet,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _faint),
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
            Container(margin: const EdgeInsets.only(top: 1), width: 12, height: 12, alignment: Alignment.center, decoration: const BoxDecoration(color: _err, shape: BoxShape.circle), child: const Text('!', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF1A0B14), height: 1))),
            const SizedBox(width: 6),
            Expanded(child: Text(error!, style: const TextStyle(fontSize: 10.5, height: 1.4, color: _err))),
          ]),
        )
      else if (note != null)
        Padding(padding: const EdgeInsets.fromLTRB(2, 5, 2, 0), child: Text(note!, style: const TextStyle(fontSize: 10.5, height: 1.4, color: _faint))),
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
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
              child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: on ? Night.night950 : Night.text)),
            ),
          ),
        ),
      );
}

/// Grey and not tappable until the form is valid; then a soft violet. No glow: it should not shout.
class _ContinueButton extends StatelessWidget {
  const _ContinueButton({required this.label, required this.saving, required this.savingLabel, required this.ready, required this.onTap});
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
        key: const ValueKey('setup-continue'),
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
