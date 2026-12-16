import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/common/widgets/edge_swipe_back.dart';
import '../../core/ai/backend_client.dart';
import '../../core/auth/auth_actions.dart';
import '../../core/auth/quota.dart';
import '../../core/auth/session.dart';
import '../../core/common/widgets/load_failure.dart';
import '../../core/settings/settings.dart';
import '../../core/time/date_formatting.dart';
import '../../features/english/application/english_feedback.dart';
import '../../features/english/domain/learner_profile.dart';
import '../../features/english/domain/study_pace.dart';
import '../../features/english/english_routes.dart';
import '../../features/english/presentation/session_chrome.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../welcome/learner_choices.dart';

/// Offers to go through the welcome again, in a release build too, for
/// testing the onboarding on a device: `--dart-define=LEERA_REPLAY_WELCOME=true`.
const _replayWelcomeInRelease = bool.fromEnvironment('LEERA_REPLAY_WELCOME');

/// The account: the plan and what is left of the quota, signing out, and
/// deleting the account.
class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key});

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  var _busy = false;

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(englishRouteName);
    }
  }

  Future<void> _signOut() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(authActionsProvider).signOut();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Forgets that the welcome was gone through: the router then opens it.
  /// What was chosen in it stays, and the welcome sets it again.
  Future<void> _replayWelcome() =>
      ref.read(settingsRepositoryProvider).write(SettingKeys.welcome, 'replay');

  Future<void> _delete() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'Leera forgets your account and the count of your corrections. '
          'Your sessions and corrections stay on this iPhone. This cannot '
          'be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('confirm-delete-account'),
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.coralStrong),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(authActionsProvider).deleteAccount();
    } on BackendException catch (e) {
      debugPrint('Deleting the account failed: $e');
      if (mounted) _say(describeBackendFailure(e.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quota = ref.watch(quotaProvider);

    final Widget plan = switch (quota) {
      AsyncData(value: final status) => _PlanCard(
        quota: status,
        onOpenPlus: () => context.pushNamed(plusRouteName),
      ),
      AsyncError() => _Card(
        child: LoadFailure(
          message: 'Your plan could not be loaded.',
          onRetry: () => ref.invalidate(quotaProvider),
        ),
      ),
      _ => const _Card(child: LinearProgressIndicator()),
    };

    return EdgeSwipeBack(
      onBack: _leave,
      child: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RoundIconButton(
                        key: const ValueKey('account-leave'),
                        icon: Icons.chevron_left_rounded,
                        label: 'Back',
                        onTap: _leave,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const Text(
                      'Account',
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
                    plan,
                    const SizedBox(height: AppSpacing.lg + 2),
                    const _LearningCard(),
                    const SizedBox(height: AppSpacing.lg + 2),
                    const _Card(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _IconTile(
                            icon: Icons.lock_outline_rounded,
                            background: AppColors.primarySoft,
                            foreground: AppColors.primary,
                          ),
                          SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Signed in with Apple',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Leera keeps no name and no email: only your '
                                  'plan and when you asked for corrections. '
                                  'Your sessions stay on this iPhone.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg + 2),
                    _Card(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          _ActionRow(
                            key: const ValueKey('sign-out'),
                            icon: Icons.logout_rounded,
                            label: 'Sign out',
                            color: AppColors.ink,
                            onTap: _busy ? null : _signOut,
                          ),
                          if (kDebugMode || _replayWelcomeInRelease) ...[
                            const Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: AppColors.surfaceMuted,
                            ),
                            _ActionRow(
                              key: const ValueKey('replay-welcome'),
                              icon: Icons.replay_rounded,
                              label: 'Replay the welcome',
                              color: AppColors.ink,
                              onTap: _busy ? null : _replayWelcome,
                            ),
                          ],
                          const Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: AppColors.surfaceMuted,
                          ),
                          _ActionRow(
                            key: const ValueKey('delete-account'),
                            icon: Icons.delete_outline_rounded,
                            label: 'Delete my account',
                            color: AppColors.coralStrong,
                            onTap: _busy ? null : _delete,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The plan, what is left of the quota, and the way to Leera Plus.
class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.quota, required this.onOpenPlus});

  final Quota quota;
  final VoidCallback onOpenPlus;

  @override
  Widget build(BuildContext context) {
    final plan = quota.plan;
    final (icon, background, foreground) = switch (plan) {
      Plan.plus => (
        Icons.auto_awesome_rounded,
        AppColors.accentSoft,
        AppColors.accentStrong,
      ),
      Plan.dev => (Icons.build_outlined, AppColors.surfaceMuted, AppColors.ink),
      Plan.free => (
        Icons.person_outline_rounded,
        AppColors.primarySoft,
        AppColors.primary,
      ),
    };

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _IconTile(
                icon: icon,
                background: background,
                foreground: foreground,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      switch (plan) {
                        Plan.plus => 'Leera Plus',
                        Plan.dev => 'Developer account',
                        Plan.free => 'Free plan',
                      },
                      key: const ValueKey('account-plan'),
                      style: const TextStyle(
                        fontFamily: displayFontFamily,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      describeQuota(quota),
                      key: const ValueKey('account-quota'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (plan == Plan.dev)
            Text(
              '${quota.used} this week. No limit while the backend lets '
              'developers sign in without Apple.',
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textMuted,
              ),
            )
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: quota.limit == 0
                    ? 1
                    : (quota.used / quota.limit).clamp(0.0, 1.0),
                minHeight: 6,
                color: quota.remaining == 0
                    ? AppColors.coral
                    : AppColors.highlight,
                backgroundColor: AppColors.surfaceMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Starts again on ${formatLongDate(quota.resetsAt.toLocal())}.',
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
          ],
          // A developer account never meets the paywall: it can preview it.
          if (plan != Plan.plus) ...[
            const SizedBox(height: AppSpacing.lg),
            BottomActionButton(
              buttonKey: const ValueKey('open-plus'),
              label: plan == Plan.dev
                  ? 'Preview Leera Plus'
                  : 'Get Leera Plus: 3 corrections a day',
              icon: Icons.auto_awesome_rounded,
              onTap: onOpenPlus,
            ),
          ],
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(18)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: AppColors.surface,
      boxShadow: AppShadows.card,
      borderRadius: BorderRadius.circular(24),
    ),
    child: child,
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 20, color: foreground),
  );
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          if (onTap != null)
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textMuted,
            ),
        ],
      ),
    ),
  );
}

/// What corrections are tuned to: the level given in the welcome (until a
/// correction estimates one), the goal and the first language; and the
/// weekly plan. Each can be changed here.
class _LearningCard extends ConsumerWidget {
  const _LearningCard();

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String key,
    required String? current,
    required Widget Function(String? value, ValueChanged<String?> onChanged)
    choices,
  }) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheet) => _EditSheet(
      title: title,
      initial: current,
      choices: choices,
      onSave: (value) async {
        // A week needs a day: with none chosen, it stays as it was.
        if (key == SettingKeys.weeklyPlan && value == null) return;
        final settings = ref.read(settingsRepositoryProvider);
        await settings.write(key, value ?? '');
      },
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estimated = ref.watch(feedbackHistoryProvider).value?.level;
    final given = _orNull(ref.watch(selfAssessedLevelProvider).value);
    final goal = LearnerGoal.fromName(ref.watch(goalSettingProvider).value);
    final language = _orNull(ref.watch(firstLanguageProvider).value);
    final plan = WeeklyPlan.stored(
      plan: ref.watch(weeklyPlanSettingProvider).value,
      pace: ref.watch(studyPaceSettingProvider).value,
    );

    return _Card(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          _ActionRow(
            key: const ValueKey('edit-level'),
            icon: Icons.trending_up_rounded,
            label: estimated != null
                ? 'Level $estimated, estimated by Claude'
                : given != null
                ? 'Level $given, your estimate'
                : 'Your level',
            color: AppColors.ink,
            // Once Claude has estimated it, there is nothing to set.
            onTap: estimated != null
                ? null
                : () => _edit(
                    context,
                    ref,
                    title: 'Where is your English today?',
                    key: SettingKeys.selfAssessedLevel,
                    current: given,
                    choices: (value, onChanged) =>
                        LevelChoices(level: value, onChanged: onChanged),
                  ),
          ),
          const _RowDivider(),
          _ActionRow(
            key: const ValueKey('edit-goal'),
            icon: Icons.flag_outlined,
            label: goal?.label ?? 'Why you learn English',
            color: AppColors.ink,
            onTap: () => _edit(
              context,
              ref,
              title: 'Why are you learning English?',
              key: SettingKeys.goal,
              current: goal?.name,
              choices: (value, onChanged) => GoalChoices(
                goal: LearnerGoal.fromName(value),
                onChanged: (goal) => onChanged(goal.name),
              ),
            ),
          ),
          const _RowDivider(),
          _ActionRow(
            key: const ValueKey('edit-week'),
            icon: Icons.schedule_rounded,
            label: plan == null
                ? 'Your week'
                : '${plan.daysLabel}, ${plan.minutes} min a day',
            color: AppColors.ink,
            onTap: () => _edit(
              context,
              ref,
              title: 'Your week',
              key: SettingKeys.weeklyPlan,
              current: (plan ?? WeeklyPlan.standard).encode(),
              choices: (value, onChanged) => RhythmPicker(
                plan:
                    WeeklyPlan.decode(value) ??
                    WeeklyPlan(
                      minutes: (plan ?? WeeklyPlan.standard).minutes,
                      days: const {},
                    ),
                onChanged: (next) =>
                    onChanged(next.days.isEmpty ? null : next.encode()),
              ),
            ),
          ),
          const _RowDivider(),
          _ActionRow(
            key: const ValueKey('edit-language'),
            icon: Icons.translate_rounded,
            label: language == null
                ? 'Your first language'
                : 'First language: $language',
            color: AppColors.ink,
            onTap: () => _edit(
              context,
              ref,
              title: 'What is your first language?',
              key: SettingKeys.firstLanguage,
              current: language,
              choices: (value, onChanged) =>
                  FirstLanguageChoices(language: value, onChanged: onChanged),
            ),
          ),
        ],
      ),
    );
  }

  /// A setting cleared is stored empty.
  static String? _orNull(String? value) =>
      value == null || value.trim().isEmpty ? null : value;
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: AppColors.surfaceMuted,
  );
}

/// A sheet with one choice to change, and Save.
class _EditSheet extends StatefulWidget {
  const _EditSheet({
    required this.title,
    required this.initial,
    required this.choices,
    required this.onSave,
  });

  final String title;
  final String? initial;
  final Widget Function(String? value, ValueChanged<String?> onChanged) choices;
  final Future<void> Function(String? value) onSave;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late String? _value = widget.initial;
  var _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    try {
      await widget.onSave(_value);
      navigator.pop();
    } on Object catch (e) {
      debugPrint('Saving the learner profile failed: $e');
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                fontFamily: displayFontFamily,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            widget.choices(_value, (value) => setState(() => _value = value)),
            const SizedBox(height: AppSpacing.lg),
            BottomActionButton(
              buttonKey: const ValueKey('save-learning'),
              label: 'Save',
              icon: Icons.check_rounded,
              onTap: _saving ? null : _save,
            ),
          ],
        ),
      ),
    ),
  );
}
