import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/campus_time.dart';
import '../../core/format.dart';
import '../calendar/calendar_models.dart';
import 'reminder_models.dart';
import 'reminder_notifications.dart';
import 'reminders_controller.dart';

/// Hatırlatıcı ekleme/düzenleme penceresini açar.
/// [entry]: takvimden kuruluyorsa ilgili kayıt. [reminder]: düzenlenen kayıt.
Future<void> showReminderForm(
  BuildContext context, {
  CalendarEntry? entry,
  Reminder? reminder,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => _ReminderForm(
      source: entry == null
          ? reminder?.source
          : ReminderSource.fromEntry(entry),
      reminder: reminder,
    ),
  );
  if (message != null) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ReminderForm extends ConsumerStatefulWidget {
  const _ReminderForm({this.source, this.reminder});

  final ReminderSource? source;
  final Reminder? reminder;

  @override
  ConsumerState<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends ConsumerState<_ReminderForm> {
  static const _defaultHour = 9;
  static const _maxTitle = 400;
  static const _pastError = 'Hatırlatma zamanı geçmişte olamaz.';

  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.reminder?.title ?? widget.source?.title,
  );
  late DateTime _day;
  late TimeOfDay _time;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.reminder?.at;
    if (existing != null) {
      _day = dayOf(existing);
      _time = TimeOfDay.fromDateTime(existing);
      return;
    }
    _time = const TimeOfDay(hour: _defaultHour, minute: 0);
    final suggestions = _suggestions();
    if (widget.source != null && suggestions.isEmpty) {
      // Son günün sabahı geçti: yarın geç olur, bugünün sonraki saati önerilir
      final now = campusNow();
      _day = dayOf(now);
      _time = now.hour < 23
          ? TimeOfDay(hour: now.hour + 1, minute: 0)
          : const TimeOfDay(hour: 23, minute: 59);
      return;
    }
    final dayBefore = widget.source?.startDate.subtract(
      const Duration(days: 1),
    );
    _day = suggestions.isEmpty
        ? dayOf(campusNow()).add(const Duration(days: 1))
        : suggestions.any((s) => s.$2 == dayBefore)
        ? dayBefore!
        : suggestions.first.$2;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  DateTime get _at =>
      DateTime.utc(_day.year, _day.month, _day.day, _time.hour, _time.minute);

  /// Takvim kaydına göre hâlâ kurulabilecek hazır günler.
  List<(String, DateTime)> _suggestions() {
    final source = widget.source;
    if (source == null) return const [];
    final now = campusNow();
    final start = source.startDate;
    final days = [
      ('1 hafta önce', start.subtract(const Duration(days: 7))),
      ('3 gün önce', start.subtract(const Duration(days: 3))),
      ('1 gün önce', start.subtract(const Duration(days: 1))),
      ('Başlangıç günü', start),
      if (source.endDate != start) ('Son gün', source.endDate),
    ];
    return [
      for (final (label, day) in days)
        if (day.add(const Duration(hours: _defaultHour)).isAfter(now))
          (label, day),
    ];
  }

  /// Seçici kapanınca klavye yeniden açılıp formu itmesin.
  void _hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  Future<void> _pickDay() async {
    _hideKeyboard();
    final today = dayOf(campusNow());
    final picked = await showDatePicker(
      context: context,
      initialDate: _day.isBefore(today) ? today : _day,
      firstDate: today,
      lastDate: DateTime.utc(today.year + 3, 12, 31),
      helpText: 'Hatırlatma günü',
    );
    if (picked != null && mounted) setState(() => _day = dayOf(picked));
  }

  Future<void> _pickTime() async {
    _hideKeyboard();
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Hatırlatma saati',
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    if (!_at.isAfter(campusNow())) {
      setState(() => _error = _pastError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final allowed = await ref
          .read(reminderNotificationsProvider)
          .requestPermission();
      ref.invalidate(notificationsAllowedProvider);
      await ref
          .read(remindersProvider.notifier)
          .save(
            id: widget.reminder?.id,
            title: _title.text,
            at: _at,
            source: widget.source,
          );
      if (!mounted) return;
      Navigator.pop(
        context,
        allowed
            ? 'Hatırlatıcı kuruldu: ${formatDateTime(_at)}'
            : 'Hatırlatıcı kaydedildi ama bildirim izni kapalı; '
                  'bildirim gösterilmeyecek.',
      );
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        // İzin penceresi açıkken seçilen dakika geçmiş olabilir
        _error = _at.isAfter(campusNow())
            ? 'Hatırlatıcı kurulamadı. Tekrar deneyin.'
            : _pastError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final source = widget.source;
    final suggestions = _suggestions();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.reminder == null
                  ? 'Hatırlatıcı ekle'
                  : 'Hatırlatıcıyı düzenle',
              style: theme.textTheme.titleLarge,
            ),
            if (source != null) ...[
              const SizedBox(height: 4),
              Text(
                'Takvim tarihi: '
                '${formatDateRange(source.startDate, source.endDate)}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Başlık',
                hintText: 'Örneğin: Ağ tabanlı teknolojiler vizesi',
                border: OutlineInputBorder(),
              ),
              minLines: 1,
              maxLines: 3,
              maxLength: _maxTitle,
              buildCounter: (
                _, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null,
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Hatırlatıcı başlığını yazın.'
                  : null,
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final (label, day) in suggestions)
                    ChoiceChip(
                      label: Text(label),
                      selected: _day == day,
                      onSelected: (_) => setState(() => _day = day),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDay,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(formatDate(_day)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule),
                    label: Text(formatTime(_at)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Saat Türkiye saatidir.', style: theme.textTheme.bodySmall),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}
