import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../services/bmi_calculator.dart';
import '../../state/providers.dart';
import '../shared.dart';

class BmiCard extends ConsumerStatefulWidget {
  const BmiCard({
    required this.memberId,
    required this.fallbackMembers,
    this.compact = false,
    super.key,
  });

  final int? memberId;
  final List<Map<String, Object?>> fallbackMembers;
  final bool compact;

  @override
  ConsumerState<BmiCard> createState() => _BmiCardState();
}

class _BmiCardState extends ConsumerState<BmiCard> {
  late Future<_BmiCardData> _data;
  bool _detailsExpanded = false;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  void didUpdateWidget(covariant BmiCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.memberId != oldWidget.memberId ||
        !identical(widget.fallbackMembers, oldWidget.fallbackMembers)) {
      _data = _load();
      _detailsExpanded = false;
    }
  }

  Future<_BmiCardData> _load() async {
    final db = ref.read(databaseProvider);
    final memberId =
        widget.memberId ??
        (widget.fallbackMembers.isEmpty
            ? await db.ensureStarterProfile()
            : widget.fallbackMembers.first['id'] as int);
    final member = await db.familyMember(memberId);
    final record = await db.bmiMeasurement(memberId);
    if (record == null) {
      return _BmiCardData(memberId: memberId, member: member, record: null);
    }

    final height = (record['height_cm'] as num?)?.toDouble();
    final weight = (record['weight_kg'] as num?)?.toDouble();
    final bmi = (record['bmi'] as num?)?.toDouble();
    final ageMonths = (record['age_months'] as num?)?.toDouble();
    if (height == null ||
        weight == null ||
        bmi == null ||
        ageMonths == null ||
        !height.isFinite ||
        !weight.isFinite ||
        !bmi.isFinite ||
        !ageMonths.isFinite) {
      throw const BmiInputException('bmiCalculationUnavailable');
    }
    final calculatedBmi = weight / math.pow(height / 100, 2);
    if (!calculatedBmi.isFinite || (calculatedBmi - bmi).abs() > .01) {
      throw const BmiInputException('bmiCalculationUnavailable');
    }
    final calculation = await BmiCalculator.fromStored(
      bmi: calculatedBmi,
      ageMonths: ageMonths,
      sex: record['reference_sex'] as String?,
    );
    return _BmiCardData(
      memberId: memberId,
      member: member,
      record: record,
      calculation: calculation,
    );
  }

  Future<void> _edit(_BmiCardData data) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _BmiInputSheet(
        memberId: data.memberId,
        existing: data.record,
        profileBirthDate: data.member?['birth_date'] as String?,
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _data = _load();
        _detailsExpanded = widget.compact;
      });
      ref.read(refreshProvider.notifier).refresh();
      showMessage(context, S.t(context, 'bmiSaved'));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_BmiCardData>(
    future: _data,
    builder: (context, snapshot) {
      if (!snapshot.hasData &&
          snapshot.connectionState != ConnectionState.done) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 14),
                Text(S.t(context, 'bmiTitle')),
              ],
            ),
          ),
        );
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return _BmiLoadError(
          error: snapshot.error,
          onRetry: () => setState(() => _data = _load()),
        );
      }
      final data = snapshot.data!;
      return _BmiCardBody(
        data: data,
        onEdit: () => _edit(data),
        isRefreshing: snapshot.connectionState != ConnectionState.done,
        compact: widget.compact,
        detailsExpanded: _detailsExpanded,
        onToggleDetails: () =>
            setState(() => _detailsExpanded = !_detailsExpanded),
      );
    },
  );
}

class _BmiCardData {
  const _BmiCardData({
    required this.memberId,
    required this.member,
    required this.record,
    this.calculation,
  });

  final int memberId;
  final Map<String, Object?>? member;
  final Map<String, Object?>? record;
  final BmiCalculation? calculation;
}

class _BmiLoadError extends StatelessWidget {
  const _BmiLoadError({required this.error, required this.onRetry});
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(S.t(context, 'bmiLoadError'))),
            ],
          ),
          if (error is BmiInputException)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                S.t(context, (error! as BmiInputException).messageKey),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(S.t(context, 'bmiRetry')),
          ),
        ],
      ),
    ),
  );
}

class _BmiCardBody extends StatelessWidget {
  const _BmiCardBody({
    required this.data,
    required this.onEdit,
    required this.isRefreshing,
    required this.compact,
    required this.detailsExpanded,
    required this.onToggleDetails,
  });
  final _BmiCardData data;
  final VoidCallback onEdit;
  final bool isRefreshing;
  final bool compact;
  final bool detailsExpanded;
  final VoidCallback onToggleDetails;

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final result = data.calculation;
    final record = data.record;
    final colors = _bmiColors(isLight);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Card(
      color: isLight ? null : neonSurfaceRaised,
      elevation: isLight ? 0 : 1,
      shadowColor: isLight
          ? Colors.transparent
          : neonAqua.withValues(alpha: .035),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    S.t(context, 'bmiTitle'),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: isLight ? forest : neonText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isRefreshing)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        S.t(context, 'bmiCalculating'),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  )
                else if (record != null)
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: Text(S.t(context, 'bmiUpdateDetails')),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            AnimatedSize(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (compact && !detailsExpanded)
                    if (record == null)
                      _BmiCompactEmpty(
                        isRefreshing: isRefreshing,
                        onEdit: onEdit,
                      )
                    else if (result != null)
                      _BmiCompactResult(
                        record: record,
                        result: result,
                        colors: colors,
                        reduceMotion: reduceMotion,
                        onToggleDetails: onToggleDetails,
                      )
                    else
                      _BmiLoadError(error: null, onRetry: onEdit)
                  else if (record == null) ...[
                    _BmiGauge(
                      fraction: null,
                      category: null,
                      centerValue: '—',
                      centerLabel: S.t(context, 'bmiLabel'),
                      isPediatric: false,
                      reduceMotion: reduceMotion,
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          const _FriendlyHealthIllustration(),
                          const SizedBox(height: 10),
                          Text(
                            S.t(context, 'bmiEmptyTitle'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            S.t(context, 'bmiEmptyDescription'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 13),
                          FilledButton.icon(
                            onPressed: isRefreshing ? null : onEdit,
                            icon: const Icon(Icons.add_rounded),
                            label: Text(S.t(context, 'bmiAddHeightWeight')),
                          ),
                        ],
                      ),
                    ),
                  ] else if (result != null) ...[
                    Semantics(
                      label: S.t(context, 'bmiTitle'),
                      value: result.category == null
                          ? result.bmi.toStringAsFixed(1)
                          : '${result.bmi.toStringAsFixed(1)}, ${S.t(context, _categoryNameKey(result.category!, result.isAdult))}',
                      child: _BmiGauge(
                        fraction: result.gaugeFraction,
                        category: result.category,
                        centerValue: result.bmi.toStringAsFixed(1),
                        centerLabel: S.t(context, 'bmiLabel'),
                        isPediatric: !result.isAdult,
                        reduceMotion: reduceMotion,
                      ),
                    ),
                    if (result.category != null) ...[
                      const SizedBox(height: 4),
                      Center(
                        child: AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          child: _CategoryBadge(
                            key: ValueKey(result.category),
                            label: S.t(
                              context,
                              _categoryNameKey(
                                result.category!,
                                result.isAdult,
                              ),
                            ),
                            color: colors[_categoryIndex(result.category!)],
                          ),
                        ),
                      ),
                    ],
                    if (result.percentile != null) ...[
                      const SizedBox(height: 7),
                      Center(
                        child: Text(
                          _percentileLabel(context, result.percentile!),
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                    if (result.pediatricReferenceUnavailable) ...[
                      const SizedBox(height: 10),
                      _InfoNote(text: S.t(context, 'bmiUnderTwo')),
                    ],
                    const SizedBox(height: 14),
                    if (!result.pediatricReferenceUnavailable)
                      _BmiLegend(isPediatric: !result.isAdult, colors: colors),
                    const SizedBox(height: 12),
                    Text(
                      S
                          .t(context, 'bmiHeightWeightSummary')
                          .replaceFirst(
                            '{height}',
                            (record['height_cm'] as num).toStringAsFixed(1),
                          )
                          .replaceFirst(
                            '{weight}',
                            (record['weight_kg'] as num).toStringAsFixed(1),
                          ),
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${S.t(context, 'bmiUpdated')} ${localizedDateFormat(context, 'd MMM yyyy').format(DateTime.parse(record['updated_at'] as String))}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _InfoNote(
                      text: S.t(
                        context,
                        result.isAdult
                            ? 'bmiAdultDisclaimer'
                            : 'bmiPediatricDisclaimer',
                      ),
                    ),
                  ] else
                    _BmiLoadError(error: null, onRetry: onEdit),
                  if (compact && detailsExpanded)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: onToggleDetails,
                        icon: const Icon(Icons.expand_less_rounded, size: 18),
                        label: Text(S.t(context, 'bmiHideDetails')),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BmiCompactEmpty extends StatelessWidget {
  const _BmiCompactEmpty({required this.isRefreshing, required this.onEdit});

  final bool isRefreshing;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: color.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(15),
              ),
              child: SizedBox(
                width: 46,
                height: 46,
                child: Icon(Icons.monitor_weight_outlined, color: color),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    S.t(context, 'bmiEmptyTitle'),
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    S.t(context, 'bmiEmptyDescription'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: isRefreshing ? null : onEdit,
            icon: const Icon(Icons.add_rounded),
            label: Text(S.t(context, 'bmiAddHeightWeight')),
          ),
        ),
      ],
    );
  }
}

class _BmiCompactResult extends StatelessWidget {
  const _BmiCompactResult({
    required this.record,
    required this.result,
    required this.colors,
    required this.reduceMotion,
    required this.onToggleDetails,
  });

  final Map<String, Object?> record;
  final BmiCalculation result;
  final List<Color> colors;
  final bool reduceMotion;
  final VoidCallback onToggleDetails;

  @override
  Widget build(BuildContext context) {
    final height = (record['height_cm'] as num).toStringAsFixed(1);
    final weight = (record['weight_kg'] as num).toStringAsFixed(1);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (result.category != null)
                    _CategoryBadge(
                      label: S.t(
                        context,
                        _categoryNameKey(result.category!, result.isAdult),
                      ),
                      color: colors[_categoryIndex(result.category!)],
                    ),
                  if (result.percentile != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _percentileLabel(context, result.percentile!),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  Text(
                    '${S.t(context, 'bmiHeight')}: $height ${S.t(context, 'bmiUnitCm')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${S.t(context, 'bmiWeight')}: $weight',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 158,
              child: Semantics(
                label: S.t(context, 'bmiTitle'),
                value: result.category == null
                    ? result.bmi.toStringAsFixed(1)
                    : '${result.bmi.toStringAsFixed(1)}, ${S.t(context, _categoryNameKey(result.category!, result.isAdult))}',
                child: _BmiGauge(
                  fraction: result.gaugeFraction,
                  category: result.category,
                  centerValue: result.bmi.toStringAsFixed(1),
                  centerLabel: S.t(context, 'bmiLabel'),
                  isPediatric: !result.isAdult,
                  reduceMotion: reduceMotion,
                  compact: true,
                ),
              ),
            ),
          ],
        ),
        if (result.pediatricReferenceUnavailable) ...[
          const SizedBox(height: 4),
          _InfoNote(text: S.t(context, 'bmiUnderTwo')),
        ],
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: onToggleDetails,
            icon: const Icon(Icons.expand_more_rounded, size: 18),
            label: Text(S.t(context, 'bmiViewDetails')),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ),
      ],
    );
  }
}

class _FriendlyHealthIllustration extends StatelessWidget {
  const _FriendlyHealthIllustration();

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final color = isLight ? brand : neonMint;
    return Semantics(
      label: S.t(context, 'bmiEmptyHint'),
      child: SizedBox(
        width: 76,
        height: 68,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.health_and_safety_rounded,
                color: color,
                size: 36,
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isLight ? lightLemon : neonLime,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (isLight ? lightLemon : neonLime).withValues(
                        alpha: .28,
                      ),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.favorite_rounded, size: 14, color: forest),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BmiGauge extends StatelessWidget {
  const _BmiGauge({
    required this.fraction,
    required this.category,
    required this.centerValue,
    required this.centerLabel,
    required this.isPediatric,
    required this.reduceMotion,
    this.compact = false,
  });

  final double? fraction;
  final BmiCategory? category;
  final String centerValue;
  final String centerLabel;
  final bool isPediatric;
  final bool reduceMotion;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final colors = _bmiColors(isLight);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 340.0;
        final height = compact
            ? (width * .56).clamp(88.0, 102.0).toDouble()
            : (width * .56).clamp(176.0, 225.0).toDouble();
        return SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  end: category == null
                      ? -1
                      : _categoryIndex(category!).toDouble(),
                ),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
                builder: (context, animatedCategory, _) =>
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: fraction ?? 0),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 850),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedFraction, _) => CustomPaint(
                        painter: _BmiGaugePainter(
                          fraction: fraction == null ? null : animatedFraction,
                          category: category,
                          activeRange: animatedCategory < 0
                              ? null
                              : animatedCategory,
                          colors: colors,
                          isPediatric: isPediatric,
                          compact: compact,
                          neutral: isLight
                              ? const Color(0xFFD8E6E3)
                              : const Color(0xFF2B4743),
                        ),
                      ),
                    ),
              ),
              Align(
                alignment: compact
                    ? const Alignment(0, .35)
                    : const Alignment(0, .42),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _AnimatedBmiValue(
                      value: centerValue,
                      reduceMotion: reduceMotion,
                      color: isLight ? forest : neonText,
                      compact: compact,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      centerLabel,
                      style: TextStyle(
                        fontSize: compact ? 10 : 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedBmiValue extends StatelessWidget {
  const _AnimatedBmiValue({
    required this.value,
    required this.reduceMotion,
    required this.color,
    this.compact = false,
  });

  final String value;
  final bool reduceMotion;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final numeric = double.tryParse(value);
    final style = Theme.of(context).textTheme.headlineMedium?.copyWith(
      fontSize: compact ? 25 : 38,
      height: 1,
      fontWeight: FontWeight.w800,
      color: color,
    );
    if (numeric == null) return Text(value, style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: numeric),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) =>
          Text(animated.toStringAsFixed(1), style: style),
    );
  }
}

class _BmiGaugePainter extends CustomPainter {
  const _BmiGaugePainter({
    required this.fraction,
    required this.category,
    required this.activeRange,
    required this.colors,
    required this.isPediatric,
    required this.neutral,
    required this.compact,
  });

  final double? fraction;
  final BmiCategory? category;
  final double? activeRange;
  final List<Color> colors;
  final bool isPediatric;
  final Color neutral;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * .88);
    final radius = math.min(size.width * .43, size.height * .77).toDouble();
    final rect = Rect.fromCircle(center: center, radius: radius);
    final stroke = compact ? 10.0 : 17.0;
    final track = Paint()
      ..color = neutral
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi, math.pi, false, track);

    if (activeRange != null) {
      final breaks = isPediatric
          ? const [0.0, .05, .85, .95, 1.0]
          : const [0.0, 6.5 / 28, 13 / 28, 18 / 28, 1.0];
      for (var i = 0; i < 4; i++) {
        final start = breaks[i];
        final end = breaks[i + 1];
        final strength = (1 - (i - activeRange!).abs().clamp(0.0, 1.0))
            .toDouble();
        final paint = Paint()
          ..color = colors[i].withValues(alpha: .42 + .58 * strength)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke - 1 + strength
          ..strokeCap = StrokeCap.butt;
        final gap = .008;
        canvas.drawArc(
          rect,
          math.pi + math.pi * (start + (i == 0 ? 0 : gap)),
          math.pi * (end - start - gap),
          false,
          paint,
        );
      }
    }

    if (fraction != null && fraction!.isFinite) {
      final angle = math.pi + math.pi * fraction!.clamp(0.0, 1.0);
      final tip = Offset(
        center.dx + math.cos(angle) * (radius - 3),
        center.dy + math.sin(angle) * (radius - 3),
      );
      final pointerColor = category == null
          ? neutral
          : colors[_categoryIndex(category!)];
      final direction = Offset(math.cos(angle), math.sin(angle));
      final pointerStart = center + direction * (radius * .82);
      canvas.drawLine(
        pointerStart,
        tip,
        Paint()
          ..color = neutral.withValues(alpha: .95)
          ..strokeWidth = compact ? 5 : 7
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        pointerStart,
        tip,
        Paint()
          ..color = pointerColor
          ..strokeWidth = compact ? 2.6 : 3.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(tip, compact ? 5 : 7, Paint()..color = neutral);
      canvas.drawCircle(tip, compact ? 3 : 4, Paint()..color = pointerColor);
    }
  }

  @override
  bool shouldRepaint(covariant _BmiGaugePainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.category != category ||
      oldDelegate.activeRange != activeRange ||
      oldDelegate.isPediatric != isPediatric ||
      oldDelegate.compact != compact ||
      oldDelegate.neutral != neutral ||
      !listEquals(oldDelegate.colors, colors);
}

class _BmiLegend extends StatelessWidget {
  const _BmiLegend({required this.isPediatric, required this.colors});
  final bool isPediatric;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final keys = isPediatric
        ? const [
            ('bmiUnderweight', 'bmiPediatricRangeUnderweight'),
            ('bmiHealthyWeight', 'bmiPediatricRangeNormal'),
            ('bmiOverweight', 'bmiPediatricRangeOverweight'),
            ('bmiObese', 'bmiPediatricRangeObese'),
          ]
        : const [
            ('bmiUnderweight', 'bmiAdultRangeUnderweight'),
            ('bmiNormal', 'bmiAdultRangeNormal'),
            ('bmiOverweight', 'bmiAdultRangeOverweight'),
            ('bmiObese', 'bmiAdultRangeObese'),
          ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 9,
          children: [
            for (var i = 0; i < keys.length; i++)
              SizedBox(
                width: tileWidth,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors[i],
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox(width: 9, height: 9),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.t(context, keys[i].$1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            S.t(context, keys[i].$2),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.label, required this.color, super.key});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .13),
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: color.withValues(alpha: .55)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest
          .withValues(alpha: .45),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 17,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 12, height: 1.35)),
        ),
      ],
    ),
  );
}

List<Color> _bmiColors(bool isLight) => isLight
    ? const [
        Color(0xFF277FC2),
        Color(0xFF188156),
        Color(0xFFBA6908),
        Color(0xFFC24750),
      ]
    : const [
        Color(0xFF58BDF5),
        Color(0xFF65BD83),
        Color(0xFFFFB35C),
        neonCoral,
      ];

int _categoryIndex(BmiCategory category) => switch (category) {
  BmiCategory.underweight => 0,
  BmiCategory.normal => 1,
  BmiCategory.overweight => 2,
  BmiCategory.obese => 3,
};

String _categoryNameKey(BmiCategory category, bool isAdult) =>
    switch (category) {
      BmiCategory.underweight => 'bmiUnderweight',
      BmiCategory.normal => isAdult ? 'bmiNormal' : 'bmiHealthyWeight',
      BmiCategory.overweight => 'bmiOverweight',
      BmiCategory.obese => 'bmiObese',
    };

String _percentileLabel(BuildContext context, double percentile) {
  final rounded = percentile.round();
  final template = S
      .t(context, 'bmiPercentile')
      .replaceFirst('{value}', '$rounded');
  if (Localizations.localeOf(context).languageCode == 'hi') return template;
  final lastTwo = rounded % 100;
  final suffix = lastTwo >= 11 && lastTwo <= 13
      ? 'th'
      : switch (rounded % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return template.replaceFirst('{suffix}', suffix);
}

class _BmiInputSheet extends ConsumerStatefulWidget {
  const _BmiInputSheet({
    required this.memberId,
    required this.existing,
    required this.profileBirthDate,
  });

  final int memberId;
  final Map<String, Object?>? existing;
  final String? profileBirthDate;

  @override
  ConsumerState<_BmiInputSheet> createState() => _BmiInputSheetState();
}

enum _HeightUnit { cm, inch, feet }

class _BmiInputSheetState extends ConsumerState<_BmiInputSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _height;
  late final TextEditingController _weight;
  DateTime? _birthDate;
  String? _sex;
  String? _birthDateError;
  String? _formError;
  _HeightUnit _heightUnit = _HeightUnit.cm;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final record = widget.existing;
    _height = TextEditingController(
      text: record == null ? '' : (record['height_cm'] as num).toString(),
    );
    _weight = TextEditingController(
      text: record == null ? '' : (record['weight_kg'] as num).toString(),
    );
    final date = record?['birth_date'] as String? ?? widget.profileBirthDate;
    _birthDate = date == null ? null : DateTime.tryParse(date);
    _sex = record?['reference_sex'] as String?;
  }

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  bool get _needsSex {
    final birthDate = _birthDate;
    if (birthDate == null) return false;
    final age = BmiCalculator.ageInMonths(birthDate, DateTime.now());
    return age >= 24 && age < 240;
  }

  String? _validateHeight(String? raw) {
    final value = _parse(raw);
    if (value == null || !value.isFinite || value <= 0) {
      return _heightInvalidMessage;
    }
    final centimeters = value * _centimetersPerUnit;
    if (!centimeters.isFinite ||
        centimeters < BmiCalculator.minimumHeightCm ||
        centimeters > BmiCalculator.maximumHeightCm) {
      return _heightInvalidMessage;
    }
    return null;
  }

  String get _heightInvalidMessage => S.t(context, switch (_heightUnit) {
    _HeightUnit.cm => 'bmiHeightInvalidCm',
    _HeightUnit.inch => 'bmiHeightInvalidInch',
    _HeightUnit.feet => 'bmiHeightInvalidFeet',
  });

  double get _centimetersPerUnit => switch (_heightUnit) {
    _HeightUnit.cm => 1,
    _HeightUnit.inch => 2.54,
    _HeightUnit.feet => 30.48,
  };

  String _heightUnitLabel(_HeightUnit unit) => S.t(context, switch (unit) {
    _HeightUnit.cm => 'bmiUnitCm',
    _HeightUnit.inch => 'bmiUnitInch',
    _HeightUnit.feet => 'bmiUnitFeet',
  });

  void _changeHeightUnit(_HeightUnit? unit) {
    if (unit == null || unit == _heightUnit) return;
    final value = _parse(_height.text);
    final converted = value == null || !value.isFinite
        ? null
        : value *
              _centimetersPerUnit /
              switch (unit) {
                _HeightUnit.cm => 1,
                _HeightUnit.inch => 2.54,
                _HeightUnit.feet => 30.48,
              };
    setState(() {
      if (converted != null && converted.isFinite) {
        _height.text = converted
            .toStringAsFixed(2)
            .replaceFirst(RegExp(r'\.0+$'), '')
            .replaceFirst(RegExp(r'(\.\d*?)0+$'), r'$1');
      }
      _heightUnit = unit;
      _formError = null;
    });
  }

  String? _validateWeight(String? raw) {
    final value = _parse(raw);
    if (value == null || !value.isFinite || value <= 0) {
      return S.t(context, 'bmiWeightInvalid');
    }
    if (value < BmiCalculator.minimumWeightKg ||
        value > BmiCalculator.maximumWeightKg) {
      return S.t(context, 'bmiWeightInvalid');
    }
    return null;
  }

  double? _parse(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: S.t(context, 'bmiChooseBirthDate'),
    );
    if (picked != null) {
      setState(() {
        _birthDate = picked;
        _birthDateError = null;
        _formError = null;
        if (!_needsSex) _sex = null;
      });
    }
  }

  Future<void> _save() async {
    final fieldsValid = _formKey.currentState?.validate() ?? false;
    final date = _birthDate;
    final dateError = date == null
        ? S.t(context, 'bmiBirthDateRequired')
        : date.isAfter(DateTime.now())
        ? S.t(context, 'bmiBirthDateInvalid')
        : null;
    final sexError = _needsSex && _sex == null;
    setState(() {
      _birthDateError = dateError;
      _formError = !fieldsValid || dateError != null || sexError
          ? S.t(context, 'bmiValidationError')
          : null;
    });
    if (!fieldsValid || dateError != null || sexError || date == null) return;

    final height = _parse(_height.text)! * _centimetersPerUnit;
    final weight = _parse(_weight.text)!;
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      final calculation = await BmiCalculator.calculate(
        heightCm: height,
        weightKg: weight,
        birthDate: date,
        measuredAt: now,
        sex: _sex,
      );
      await ref
          .read(databaseProvider)
          .saveBmiMeasurement(
            memberId: widget.memberId,
            heightCm: height,
            weightKg: weight,
            bmi: calculation.bmi,
            birthDate: DateFormat('yyyy-MM-dd').format(date),
            ageMonths: calculation.ageMonths,
            referenceSex: calculation.requiresSex ? _sex : null,
          );
      if (mounted) Navigator.pop(context, true);
    } on BmiInputException catch (error) {
      if (mounted) {
        setState(() {
          _formError = S.t(context, error.messageKey);
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _formError = S.t(context, 'bmiSaveError');
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: 20,
      right: 20,
      top: 8,
      bottom: MediaQuery.of(context).viewInsets.bottom + 20,
    ),
    child: FractionallySizedBox(
      heightFactor: .60,
      alignment: Alignment.bottomCenter,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    S.t(context, 'bmiUpdateDetails'),
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    S.t(context, 'bmiAdultDisclaimer'),
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _height,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: S.t(context, 'bmiHeight'),
                            prefixIcon: const Icon(Icons.height_rounded),
                            helperText: _heightUnit == _HeightUnit.feet
                                ? S.t(context, 'bmiFeetDecimalHint')
                                : null,
                          ),
                          validator: _validateHeight,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 118,
                        child: DropdownButtonFormField<_HeightUnit>(
                          initialValue: _heightUnit,
                          decoration: InputDecoration(
                            labelText: S.t(context, 'bmiHeightUnit'),
                          ),
                          items: _HeightUnit.values
                              .map(
                                (unit) => DropdownMenuItem(
                                  value: unit,
                                  child: Text(_heightUnitLabel(unit)),
                                ),
                              )
                              .toList(),
                          onChanged: _changeHeightUnit,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _weight,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: S.t(context, 'bmiWeight'),
                      prefixIcon: const Icon(Icons.monitor_weight_outlined),
                      suffixText: 'kg',
                    ),
                    validator: _validateWeight,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    S.t(context, 'bmiBirthDate'),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 5),
                  InkWell(
                    onTap: _pickBirthDate,
                    borderRadius: BorderRadius.circular(16),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.cake_outlined),
                        errorText: _birthDateError,
                      ),
                      child: Text(
                        _birthDate == null
                            ? S.t(context, 'bmiSelectBirthDate')
                            : localizedDateFormat(
                                context,
                                'd MMM yyyy',
                              ).format(_birthDate!),
                      ),
                    ),
                  ),
                  if (_needsSex) ...[
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      key: ValueKey(_sex),
                      initialValue: _sex,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'bmiSexForReference'),
                        prefixIcon: const Icon(Icons.people_alt_outlined),
                        helperText: S.t(context, 'bmiSexHelp'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'female',
                          child: Text(S.t(context, 'bmiFemale')),
                        ),
                        DropdownMenuItem(
                          value: 'male',
                          child: Text(S.t(context, 'bmiMale')),
                        ),
                      ],
                      validator: (value) =>
                          value == null ? S.t(context, 'bmiSelectSex') : null,
                      onChanged: (value) => setState(() {
                        _sex = value;
                        _formError = null;
                      }),
                    ),
                  ],
                  if (_formError != null) ...[
                    const SizedBox(height: 10),
                    _InfoNote(text: _formError!),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => Navigator.pop(context, false),
                          child: Text(S.t(context, 'cancel')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _save,
                          icon: _busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_rounded),
                          label: Text(
                            _busy
                                ? S.t(context, 'saving')
                                : S.t(context, 'save'),
                          ),
                        ),
                      ),
                    ],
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
