import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/campus_time.dart';
import '../../core/format.dart';
import '../../core/network/api_exception.dart';
import '../../core/open_link.dart';
import '../discover/discovery_states.dart';
import '../reminders/reminder_form.dart';
import '../reminders/reminders_controller.dart';
import 'calendar_models.dart';
import 'calendar_repository.dart';

class AcademicCalendarScreen extends ConsumerStatefulWidget {
  const AcademicCalendarScreen({super.key});

  @override
  ConsumerState<AcademicCalendarScreen> createState() =>
      _AcademicCalendarScreenState();
}

class _AcademicCalendarScreenState
    extends ConsumerState<AcademicCalendarScreen> {
  /// `null` = API'ye göre içinde bulunulan yıl.
  String? _year;

  /// `null` = bütün dönemler.
  CalendarTerm? _term;
  bool _showPast = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Uygulamaya ertesi gün dönülürse kalan günler yenilensin
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = academicCalendarProvider(_year);
    final hadCalendar = ref.read(provider).hasValue;
    ref.invalidate(calendarYearsProvider);
    ref.invalidate(provider);
    try {
      await ref.read(provider.future);
    } on ApiException catch (error) {
      // Takvim ekrandaysa korunur; ilk yükleme hatası listede gösterilir
      if (hadCalendar && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = academicCalendarProvider(_year);
    final calendar = ref.watch(provider);

    ref.listen(provider, (_, next) {
      if (next case AsyncData(:final value, isLoading: false)) {
        // Tarihi değişen kayıtlara bağlı hatırlatıcılara uyarı düşülür;
        // başarısız olursa takvim yine gösterilir
        ref.read(remindersProvider.notifier).reconcile(value).ignore();
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Akademik Takvim'),
        actions: [
          IconButton(
            tooltip: 'Hatırlatıcılar',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/calendar/reminders'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _filters(calendar.value?.academicYear),
                const SizedBox(height: 8),
                ...calendar.when(
                  skipError: true,
                  skipLoadingOnRefresh: calendar.hasValue,
                  loading: () => const [
                    Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                  error: (error, _) => [
                    DiscoveryMessage(
                      icon: Icons.cloud_off_outlined,
                      message: error.toString(),
                      onRetry: _refresh,
                    ),
                  ],
                  data: (value) => _content(context, value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filters(String? shownYear) {
    final years = ref.watch(calendarYearsProvider).value ?? const [];
    final selected = _year ?? shownYear;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (selected != null && years.any((y) => y != selected))
          DropdownButton<String>(
            value: selected,
            items: [
              for (final year in {selected, ...years})
                DropdownMenuItem(value: year, child: Text(year)),
            ],
            onChanged: (year) => setState(() => _year = year),
          )
        else if (selected != null)
          Text(selected, style: Theme.of(context).textTheme.titleMedium),
        for (final (term, label) in const [
          (null, 'Tümü'),
          (CalendarTerm.fall, 'Güz'),
          (CalendarTerm.spring, 'Bahar'),
        ])
          ChoiceChip(
            label: Text(label),
            selected: _term == term,
            onSelected: (_) => setState(() => _term = term),
          ),
        FilterChip(
          label: const Text('Geçmiş tarihler'),
          selected: _showPast,
          onSelected: (value) => setState(() => _showPast = value),
        ),
      ],
    );
  }

  List<Widget> _content(BuildContext context, AcademicCalendar calendar) {
    if (calendar.entries.isEmpty) {
      return const [
        DiscoveryMessage(
          icon: Icons.event_busy_outlined,
          message: 'Bu yıl için akademik takvim henüz yayımlanmamış.',
        ),
      ];
    }

    final theme = Theme.of(context);
    final now = campusNow();
    final today = dayOf(now);
    // Yıl boyu geçerli kayıtlar her iki dönemde de görünür
    final visible = calendar.entries
        .where(
          (e) =>
              (_term == null ||
                  e.term == _term ||
                  e.term == CalendarTerm.yearRound) &&
              (_showPast || !e.isPast(today)),
        )
        .toList();
    final reminded = {
      for (final reminder in ref.watch(remindersProvider).value ?? const [])
        if (reminder.isPending(now)) reminder.source?.entryId,
    };
    // Elle düzeltilmiş satırın bağlantısı bütün takvimi temsil etmez
    final source = calendar.entries.firstWhere(
      (e) => !e.isManual,
      orElse: () => calendar.entries.first,
    );
    final scopes = {for (final e in calendar.entries) e.scope};

    DateTime? month;
    return [
      if (visible.isEmpty)
        DiscoveryMessage(
          icon: Icons.event_available_outlined,
          message: _showPast
              ? 'Bu dönem için takvim kaydı yok.'
              : 'Bu seçimde yaklaşan tarih yok. Geçmiş tarihler seçeneğini '
                    'açarak önceki kayıtlara bakabilirsiniz.',
        ),
      for (final entry in visible) ...[
        if (month?.month != entry.startDate.month ||
            month?.year != entry.startDate.year)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
            child: Text(
              monthTitle(month = entry.startDate),
              style: theme.textTheme.titleMedium,
            ),
          ),
        _EntryCard(
          entry: entry,
          today: today,
          hasReminder: reminded.contains(entry.id),
          showScope: scopes.length > 1,
        ),
      ],
      const SizedBox(height: 8),
      Text(
        [
          if (scopes.length == 1 && source.scope.isNotEmpty)
            'Kapsam: ${source.scope}',
          'Fakültenizin takvimi farklı olabilir; resmî belgeyi kontrol edin.',
          if (source.sourceName.isNotEmpty) 'Kaynak: ${source.sourceName}',
          if (source.retrievedAt != null)
            'Son güncelleme: ${formatDateTime(source.retrievedAt!.toLocal())}',
        ].join('\n'),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      if (source.sourceUrl.isNotEmpty)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => openExternalLink(context, source.sourceUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Resmî takvimi aç'),
          ),
        ),
    ];
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.today,
    required this.hasReminder,
    required this.showScope,
  });

  final CalendarEntry entry;
  final DateTime today;
  final bool hasReminder;
  final bool showScope;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final past = entry.isPast(today);
    final description = entry.description?.trim() ?? '';
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${formatDateRange(entry.startDate, entry.endDate)} · '
                    '${entry.statusOn(today)}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: past
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(entry.title, style: theme.textTheme.bodyLarge),
                  if (description.isNotEmpty) Text(description, style: muted),
                  if (showScope && entry.scope.isNotEmpty)
                    Text(entry.scope, style: muted),
                ],
              ),
            ),
            if (past)
              const SizedBox(width: 12)
            else
              IconButton(
                tooltip: hasReminder
                    ? 'Hatırlatıcı kurulu; yeni ekle'
                    : 'Hatırlatıcı ekle',
                icon: Icon(
                  hasReminder
                      ? Icons.notifications_active
                      : Icons.notification_add_outlined,
                ),
                onPressed: () => showReminderForm(context, entry: entry),
              ),
          ],
        ),
      ),
    );
  }
}
