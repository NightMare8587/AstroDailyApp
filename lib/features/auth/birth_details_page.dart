import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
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
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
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
