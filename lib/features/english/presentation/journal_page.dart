import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/auth/auth_actions.dart';
import '../../../core/auth/quota.dart';
import '../../../core/auth/session.dart';
import '../../../core/common/widgets/load_failure.dart';
import '../../../core/time/calendar_date.dart';
import '../../../core/time/date_formatting.dart';
import '../../../core/time/today.dart';
import '../application/english_feedback.dart';
import '../application/english_idioms.dart';
import '../application/english_videos.dart';
import '../application/english_reviews.dart';
import '../application/english_sessions.dart';
import '../data/topic_catalog.dart';
import '../domain/kept_words.dart';
import '../domain/practice_session.dart';
import '../domain/word_review.dart';
import '../english_routes.dart';
import 'english_page.dart';
import 'session_navigation.dart';
import 'word_sort.dart';

/// The Journal tab: every word kept from the corrections, searchable, and
/// every finished session, month by month. Each opens its correction.
class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key});

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

enum _Section { words, sessions }

class _JournalPageState extends ConsumerState<JournalPage> {
  var _section = _Section.words;
  final _search = TextEditingController();

  static const double _maxWidth = 560;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(practiceStatsProvider);
    final feedbacks = ref.watch(feedbacksProvider);
    final today = ref.watch(todayProvider);

    final Widget body = switch ((stats, feedbacks)) {
      (AsyncData(value: final stats), AsyncData(value: final feedbacks)) => () {
        final sessions = {
          for (final session in stats.completed) session.id: session,
        };
        final words = keptWords(
          feedbacks,
          ofTheDay: [
            ...ref.watch(keptIdiomsProvider),
            ...ref.watch(keptVideoWordsProvider),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionSwitch(
              section: _section,
              words: words.length,
              sessions: stats.completed.length,
              onChanged: (section) => setState(() => _section = section),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_section == _Section.words && words.isNotEmpty) ...[
              _ReviewEntry(words: words, today: today),
              const SizedBox(height: AppSpacing.md),
            ],
            if (_section == _Section.words)
              _Words(
                words: words,
                sessions: sessions,
                query: _search,
                today: today,
              )
            else
              _Sessions(
                sessions: stats.completed,
                scores: {
                  for (final MapEntry(:key, :value) in feedbacks.entries)
                    key: value.scores.average,
                },
                today: today,
              ),
          ],
        );
      }(),
      (AsyncError(), _) || (_, AsyncError()) => LoadFailure(
        message: 'Your journal could not be loaded.',
        onRetry: () => ref
          ..invalidate(practiceSessionsProvider)
          ..invalidate(feedbacksProvider),
      ),
      _ => const SizedBox.shrink(),
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Journal',
                    style: TextStyle(
                      fontFamily: displayFontFamily,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                      letterSpacing: -0.7,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg + 2),
                  body,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The way to the review, with how many words are due. Reviewing is part
/// of Leera Plus: on the free plan, it leads to the paywall.
class _ReviewEntry extends ConsumerWidget {
  const _ReviewEntry({required this.words, required this.today});

  final List<KeptWord> words;
  final CalendarDate today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(wordReviewsProvider).value ?? const {};
    final plan = ref.watch(quotaProvider).value?.plan;
    final locked = plan == Plan.free;
    final due = reviewQueue(
      words,
      reviews,
      today,
      limit: words.length,
      known: ref.watch(knownWordsProvider),
    ).length;

    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        key: const ValueKey('journal-review'),
        borderRadius: BorderRadius.circular(24),
        onTap: () =>
            context.pushNamed(locked ? plusRouteName : reviewRouteName),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.highlight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.style_outlined,
                  size: 22,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Review your words',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.background,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      locked
                          ? 'With Leera Plus'
                          : due == 0
                          ? 'All caught up for today'
                          : due == 1
                          ? '1 word to review today'
                          : '$due words to review today',
                      key: const ValueKey('journal-review-due'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFD5DCE0),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                locked
                    ? Icons.lock_outline_rounded
                    : Icons.chevron_right_rounded,
                color: AppColors.background,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Words or sessions, as two pills on a white track.
class _SectionSwitch extends StatelessWidget {
  const _SectionSwitch({
    required this.section,
    required this.words,
    required this.sessions,
    required this.onChanged,
  });

  final _Section section;
  final int words;
  final int sessions;
  final ValueChanged<_Section> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.surface,
      boxShadow: AppShadows.card,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      children: [
        for (final (value, label, count) in [
          (_Section.words, 'Words', words),
          (_Section.sessions, 'Sessions', sessions),
        ])
          Expanded(
            child: Semantics(
              button: true,
              selected: value == section,
              child: Material(
                color: value == section ? AppColors.ink : Colors.transparent,
                shape: const StadiumBorder(),
                child: InkWell(
                  key: ValueKey('journal-${value.name}'),
                  customBorder: const StadiumBorder(),
                  onTap: () => onChanged(value),
                  child: Center(
                    child: Text(
                      '$label · $count',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: value == section
                            ? AppColors.surface
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Words extends StatelessWidget {
  const _Words({
    required this.words,
    required this.sessions,
    required this.query,
    required this.today,
  });

  final List<KeptWord> words;

  /// The finished sessions by id, to name and open where a word came from.
  final Map<String, PracticeSession> sessions;
  final TextEditingController query;
  final CalendarDate today;

  @override
  Widget build(BuildContext context) {
    if (words.isEmpty) {
      return const _Empty(
        key: ValueKey('journal-no-words'),
        icon: Icons.bookmark_border_rounded,
        text: 'The words to keep from your corrections will gather here.',
      );
    }
    final found = searchWords(words, query.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('journal-search'),
          controller: query,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          decoration: InputDecoration(
            hintText: 'Search your words',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: query.clear,
                  ),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Text(
              'No word matches “${query.text.trim()}”.',
              key: const ValueKey('journal-no-match'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
        for (final word in found) ...[
          if (sessions[word.sessionId] case final session)
            _WordCard(
              word: word,
              topic: session == null ? null : topicById(session.topicId).title,
              today: today,
              onTap: session == null
                  ? null
                  : () => openSession(context, session),
            ),
          const SizedBox(height: AppSpacing.sm + 2),
        ],
      ],
    );
  }
}

/// A kept word: the expression, its meaning and example, and where it
/// came from.
class _WordCard extends StatelessWidget {
  const _WordCard({
    required this.word,
    required this.topic,
    required this.today,
    required this.onTap,
  });

  final KeptWord word;

  /// The title of the topic it came from, if its session is still there.
  final String? topic;
  final CalendarDate today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final item = word.item;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      key: ValueKey('word-${word.key}'),
      color: AppColors.accentSoft,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.expression,
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 15,
                  color: AppColors.accentStrong,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.meaning,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.text),
              ),
              if (item.example.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  '“${item.example}”',
                  style: textTheme.bodySmall?.copyWith(fontSize: 12),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                [
                  word.origin ?? topic,
                  formatRelativeDay(CalendarDate.ofLocal(word.keptAt), today),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentStrong,
                ),
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              WordSortButtons(word: word),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every finished session, the latest first, under the month it was done.
class _Sessions extends StatelessWidget {
  const _Sessions({
    required this.sessions,
    required this.scores,
    required this.today,
  });

  final List<PracticeSession> sessions;
  final Map<String, double> scores;
  final CalendarDate today;

  @override
  Widget build(BuildContext context) {
    if (sessions.isEmpty) {
      return const _Empty(
        key: ValueKey('journal-no-sessions'),
        icon: Icons.history_rounded,
        text: 'Your finished sessions will gather here.',
      );
    }

    // Sessions come latest first: consecutive ones share their month.
    final months = <(String, List<PracticeSession>)>[];
    for (final session in sessions) {
      final month = _monthOf(session);
      if (months.isEmpty || months.last.$1 != month) {
        months.add((month, []));
      }
      months.last.$2.add(session);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (month, inMonth)) in months.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              month,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: AppColors.textMuted,
              ),
            ),
          ),
          for (final session in inMonth) ...[
            PracticeSessionTile(
              session: session,
              today: today,
              score: scores[session.id],
              onOpen: () => openSession(context, session),
            ),
            const SizedBox(height: AppSpacing.sm + 2),
          ],
        ],
      ],
    );
  }

  /// "OCTOBER 2026".
  static String _monthOf(PracticeSession session) {
    final day = CalendarDate.ofLocal(session.completedAt!);
    final date = formatCalendarDate(day);
    return '${date.split(' ').first} ${day.year}'.toUpperCase();
  }
}

class _Empty extends StatelessWidget {
  const _Empty({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.xl),
    decoration: BoxDecoration(
      color: AppColors.surface,
      boxShadow: AppShadows.card,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      children: [
        Icon(icon, size: 28, color: AppColors.textMuted),
        const SizedBox(height: AppSpacing.sm),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted),
        ),
      ],
    ),
  );
}
