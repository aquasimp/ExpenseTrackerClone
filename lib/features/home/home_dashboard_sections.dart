import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/home_dashboard_providers.dart';
import 'package:gist_money/shared/widgets/category_icon_badge.dart';
import 'package:gist_money/shared/widgets/empty_illustrations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shared ambient red/green summary card matching Home CASH FLOW & Analysis Summary.
class CashFlowSummaryCard extends StatelessWidget {
  const CashFlowSummaryCard({
    super.key,
    required this.spendingPaise,
    required this.incomePaise,
    required this.netPaise,
    required this.currencySymbol,
    this.showHeaderRow = true,
    this.balancesVisible = true,
    this.onToggleVisibility,
    this.selectedRange = CashFlowRange.thisMonth,
    this.onSelectRange,
    this.onTapNetBalance,
  });

  final int spendingPaise;
  final int incomePaise;
  final int netPaise;
  final String currencySymbol;
  final bool showHeaderRow;
  final bool balancesVisible;
  final VoidCallback? onToggleVisibility;
  final CashFlowRange selectedRange;
  final ValueChanged<CashFlowRange>? onSelectRange;
  final VoidCallback? onTapNetBalance;

  @override
  Widget build(BuildContext context) {
    final masked = '••••';
    final spendText = balancesVisible
        ? MoneyFormatter.format(spendingPaise, symbol: currencySymbol)
        : '$currencySymbol$masked';
    final incomeText = balancesVisible
        ? MoneyFormatter.format(incomePaise, symbol: currencySymbol)
        : '$currencySymbol$masked';
    final netText = balancesVisible
        ? MoneyFormatter.format(
            netPaise,
            symbol: currencySymbol,
            showPlusSign: true,
          )
        : masked;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.85, 0.2),
                  radius: 0.95,
                  colors: [
                    AppColors.expense.withValues(alpha: 0.14),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.85, 0.2),
                  radius: 0.95,
                  colors: [
                    AppColors.income.withValues(alpha: 0.13),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showHeaderRow) ...[
                  Row(
                    children: [
                      Text(
                        'CASH FLOW',
                        style: AppTheme.bodyStyle(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ).copyWith(letterSpacing: 0.9),
                      ),
                      const SizedBox(width: 8),
                      if (onToggleVisibility != null)
                        InkWell(
                          onTap: onToggleVisibility,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              balancesVisible
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (onSelectRange != null)
                        PopupMenuButton<CashFlowRange>(
                          color: AppColors.surfaceElevated,
                          initialValue: selectedRange,
                          onSelected: onSelectRange,
                          itemBuilder: (_) => [
                            for (final r in CashFlowRange.values)
                              PopupMenuItem(
                                value: r,
                                child: Text(r.label),
                              ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  selectedRange.label,
                                  style: AppTheme.bodyStyle(
                                    size: 13,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 17,
                                  color: AppColors.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SPENDING',
                            style: AppTheme.bodyStyle(
                              size: 12,
                              weight: FontWeight.w700,
                              color: AppColors.expense,
                            ).copyWith(letterSpacing: 0.6),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              spendText,
                              style: AppTheme.amountStyle(
                                size: 25,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'INCOME',
                            style: AppTheme.bodyStyle(
                              size: 12,
                              weight: FontWeight.w700,
                              color: AppColors.income,
                            ).copyWith(letterSpacing: 0.6),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              incomeText,
                              style: AppTheme.amountStyle(
                                size: 25,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                InkWell(
                  onTap: onTapNetBalance,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF13161C).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        CustomPaint(
                          painter: onTapNetBalance != null
                              ? _DottedUnderlinePainter()
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              'Net Balance',
                              style: AppTheme.bodyStyle(
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          netText,
                          style: AppTheme.amountStyle(
                            size: 16.5,
                            weight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DottedUnderlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textSubtle
      ..strokeWidth = 1.1;
    final y = size.height;
    for (double x = 0; x < size.width; x += 4.5) {
      canvas.drawLine(Offset(x, y), Offset(x + 2, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class MakeItYoursCard extends StatefulWidget {
  const MakeItYoursCard({super.key, required this.items});

  final List<MakeItYoursItem> items;

  @override
  State<MakeItYoursCard> createState() => _MakeItYoursCardState();
}

class _MakeItYoursCardState extends State<MakeItYoursCard> {
  bool _showCompleted = false;

  @override
  Widget build(BuildContext context) {
    final pending =
        widget.items.where((i) => !i.completed).toList(growable: false);
    final completed =
        widget.items.where((i) => i.completed).toList(growable: false);

    if (pending.isEmpty && completed.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF1D3557)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0D1B2E),
            Color(0xFF091424),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pending.isEmpty ? 'Setup complete!' : 'Make it yours',
            style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          for (final item in pending)
            InkWell(
              onTap: () => context.push(item.route),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    const Icon(
                      Icons.circle_outlined,
                      size: 19,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.title,
                        style: AppTheme.bodyStyle(
                          size: 14.5,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          if (completed.isNotEmpty) ...[
            if (pending.isNotEmpty) const SizedBox(height: 4),
            InkWell(
              onTap: () => setState(() => _showCompleted = !_showCompleted),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      _showCompleted
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Completed (${completed.length})',
                      style: AppTheme.bodyStyle(
                        size: 13.5,
                        weight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showCompleted)
              for (final item in completed)
                InkWell(
                  onTap: () => context.push(item.route),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: AppColors.income,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.title,
                            style: AppTheme.bodyStyle(
                              size: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class HomeScheduledCard extends StatelessWidget {
  const HomeScheduledCard({
    super.key,
    required this.rules,
    required this.catMap,
    required this.currencySymbol,
    required this.datePattern,
  });

  final List<ScheduledTxn> rules;
  final Map<String, Category> catMap;
  final String currencySymbol;
  final String datePattern;

  @override
  Widget build(BuildContext context) {
    final active = rules.where((r) => r.isActive).toList()
      ..sort((a, b) => a.nextRunMs.compareTo(b.nextRunMs));
    final preview = active.take(3).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Scheduled',
              style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => context.push('/scheduled'),
              child: Text(
                active.isEmpty ? 'Open' : 'Manage (${active.length})',
                style: AppTheme.bodyStyle(
                  size: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (preview.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                Text(
                  'Ready to Plan Ahead?',
                  textAlign: TextAlign.center,
                  style: AppTheme.titleStyle(size: 17, weight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Automate tracking of your future and recurring transactions effortlessly.',
                  textAlign: TextAlign.center,
                  style: AppTheme.bodyStyle(
                    size: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF282D37),
                    foregroundColor: AppColors.textPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () => context.push('/scheduled'),
                  child: Text(
                    'Set Up Scheduled',
                    style: AppTheme.titleStyle(
                      size: 14,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                for (var i = 0; i < preview.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: AppColors.cardBorder,
                    ),
                  InkWell(
                    onTap: () => context.push('/scheduled'),
                    borderRadius: BorderRadius.circular(22),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          CategoryIconBadge(
                            iconKey: catMap[preview[i].categoryId]?.iconKey ??
                                (preview[i].type == 'transfer'
                                    ? 'transfer'
                                    : 'bills'),
                            color: Color(
                              catMap[preview[i].categoryId]?.colorHex ??
                                  AppColors.accentScheduled.toARGB32(),
                            ),
                            size: 38,
                            iconSize: 18,
                            borderRadius: 12,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preview[i].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.titleStyle(
                                    size: 14.5,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Next: ${DateFormatter.formatDate(DateTime.fromMillisecondsSinceEpoch(preview[i].nextRunMs), pattern: datePattern)}',
                                  style: AppTheme.bodyStyle(
                                    size: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            MoneyFormatter.format(
                              preview[i].amountPaise,
                              symbol: currencySymbol,
                            ),
                            style: AppTheme.amountStyle(
                              size: 14.5,
                              weight: FontWeight.w700,
                              color: preview[i].type == 'income'
                                  ? AppColors.income
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class DiscoverGuide {
  const DiscoverGuide({
    required this.variant,
    required this.title,
    required this.summary,
    required this.bullets,
    required this.actionLabel,
    required this.route,
  });

  final int variant;
  final String title;
  final String summary;
  final List<String> bullets;
  final String actionLabel;
  final String route;
}

const List<DiscoverGuide> kDiscoverGuides = [
  DiscoverGuide(
    variant: 0,
    title: 'Save more money: Tips to cut unnecessary expenses',
    summary:
        'Small leaks add up quietly over a month. Review your top categories in Analysis each week to spot repeat impulse spends.',
    bullets: [
      'Audit subscriptions under Bills & Entertainment and pause anything unused.',
      'Check Day-wise Spending average bars to catch weekend spikes early.',
      'Tag discretionary purchases like coffee or delivery to measure monthly habits.',
    ],
    actionLabel: 'Open Analysis',
    route: '/analysis',
  ),
  DiscoverGuide(
    variant: 1,
    title: 'How to set up a realistic monthly budget',
    summary:
        'Effective budgets guide your decisions without feeling restrictive. Start with overall spending plus your top 2 flexible categories.',
    bullets: [
      'Set your monthly overall limit based on the previous month\'s net baseline.',
      'Turn on 80% and 100% threshold alerts so you get notified before overspending.',
      'Enable recurring carry-over once your monthly baseline feels comfortable.',
    ],
    actionLabel: 'Set Up Budget',
    route: '/budgets',
  ),
  DiscoverGuide(
    variant: 2,
    title: 'Balance Cash Flow with the 50 / 30 / 20 framework',
    summary:
        'Use Cash Flow and Categories together to keep fixed obligations around half your income while growing consistent savings.',
    bullets: [
      '50% Needs: Rent, groceries, utilities, EMIs, essential transport.',
      '30% Wants: Dining out, shopping, entertainment, travel.',
      '20% Savings & Debt Paydown: SIP transfers or extra credit card repayments.',
    ],
    actionLabel: 'Organise Categories',
    route: '/categories',
  ),
  DiscoverGuide(
    variant: 3,
    title: 'Stay ahead of credit card bills & lending dues',
    summary:
        'Track statement cycles, payment due days, and split bills with friends so nothing slips through the cracks.',
    bullets: [
      'Enable Credit Card Due Reminders inside Accounts to get alerts 3 days prior.',
      'Track shared expenses in Lending & Borrowing and settle with partial repayments.',
      'Turn on Daily Expense Reminder at your preferred evening time.',
    ],
    actionLabel: 'Manage Alerts',
    route: '/notifications',
  ),
];

class HomeDiscoverSection extends StatelessWidget {
  const HomeDiscoverSection({super.key});

  void _openGuideSheet(BuildContext context, DiscoverGuide guide) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          24 + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 120,
                width: double.infinity,
                child: DiscoverCardArt(variant: guide.variant),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              guide.title,
              style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              guide.summary,
              style: AppTheme.bodyStyle(
                size: 14,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            for (final b in guide.bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Icon(Icons.circle, size: 6, color: AppColors.income),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        b,
                        style: AppTheme.bodyStyle(size: 13.5, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryButtonBg,
                  foregroundColor: AppColors.primaryButtonFg,
                  shape: const StadiumBorder(),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  context.push(guide.route);
                },
                child: Text(guide.actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAllGuidesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          24 + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Discover Finance Guides',
              style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            for (final g in kDiscoverGuides)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: DiscoverCardArt(variant: g.variant),
                  ),
                ),
                title: Text(
                  g.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.titleStyle(size: 14.5, weight: FontWeight.w600),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(ctx);
                  _openGuideSheet(context, g);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Discover',
              style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
            ),
            const Spacer(),
            Material(
              color: AppColors.cardBg,
              shape: const StadiumBorder(
                side: BorderSide(color: AppColors.cardBorder),
              ),
              child: InkWell(
                onTap: () => _openAllGuidesSheet(context),
                customBorder: const StadiumBorder(),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  child: Text(
                    'See more',
                    style: AppTheme.bodyStyle(
                      size: 13,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 198,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kDiscoverGuides.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, idx) {
              final g = kDiscoverGuides[idx];
              return SizedBox(
                width: 254,
                child: Material(
                  color: AppColors.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: const BorderSide(color: AppColors.cardBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openGuideSheet(context, g),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 112,
                          width: double.infinity,
                          child: DiscoverCardArt(variant: g.variant),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    g.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.titleStyle(
                                      size: 14,
                                      weight: FontWeight.w700,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.cardBorder,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<void> showCustomizeHomeSheet(
  BuildContext context,
  WidgetRef ref,
  List<HomeSectionConfig> current,
) async {
  var draft = List<HomeSectionConfig>.from(current);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.cardBg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            24 + MediaQuery.viewPaddingOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Customize Home',
                    style: AppTheme.titleStyle(
                      size: 19,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setSheetState(() {
                        draft = List<HomeSectionConfig>.from(kDefaultHomeLayout);
                      });
                    },
                    child: const Text('Reset'),
                  ),
                ],
              ),
              Text(
                'Choose which sections appear on Home and adjust their order.',
                style: AppTheme.bodyStyle(
                  size: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < draft.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.scaffoldBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: i == 0
                                ? null
                                : () {
                                    setSheetState(() {
                                      final item = draft.removeAt(i);
                                      draft.insert(i - 1, item);
                                    });
                                  },
                            child: Icon(
                              Icons.keyboard_arrow_up_rounded,
                              size: 18,
                              color: i == 0
                                  ? AppColors.textSubtle.withValues(alpha: 0.3)
                                  : AppColors.textSecondary,
                            ),
                          ),
                          InkWell(
                            onTap: i == draft.length - 1
                                ? null
                                : () {
                                    setSheetState(() {
                                      final item = draft.removeAt(i);
                                      draft.insert(i + 1, item);
                                    });
                                  },
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: i == draft.length - 1
                                  ? AppColors.textSubtle.withValues(alpha: 0.3)
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          draft[i].title,
                          style: AppTheme.titleStyle(
                            size: 14.5,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Switch.adaptive(
                        value: draft[i].visible,
                        onChanged: (v) {
                          setSheetState(() {
                            draft[i] = HomeSectionConfig(
                              id: draft[i].id,
                              visible: v,
                            );
                          });
                        },
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryButtonBg,
                    foregroundColor: AppColors.primaryButtonFg,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () async {
                    await ref.read(appDatabaseProvider).setSetting(
                          'home_layout_config',
                          encodeHomeLayout(draft),
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Apply Layout'),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
