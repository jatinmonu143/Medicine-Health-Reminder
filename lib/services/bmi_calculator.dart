import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

enum BmiCategory { underweight, normal, overweight, obese }

class BmiCalculation {
  const BmiCalculation({
    required this.bmi,
    required this.ageMonths,
    required this.isAdult,
    required this.category,
    required this.percentile,
    required this.gaugeFraction,
  });

  final double bmi;
  final double ageMonths;
  final bool isAdult;
  final BmiCategory? category;
  final double? percentile;
  final double? gaugeFraction;

  bool get pediatricReferenceUnavailable => !isAdult && ageMonths < 24;
  bool get requiresSex => !isAdult && !pediatricReferenceUnavailable;
}

class BmiInputException implements Exception {
  const BmiInputException(this.messageKey);
  final String messageKey;
}

/// Adult cutoffs and CDC BMI-for-age LMS reference data for ages 2–19.
/// CDC data file: bmiagerev.csv (sex-specific LMS values, monthly age points).
class BmiCalculator {
  BmiCalculator._();

  static const double minimumHeightCm = 30.48;
  static const double maximumHeightCm = 274.32;
  static const double minimumWeightKg = 4.535;
  static const double maximumWeightKg = 453.592;
  static const String referenceAsset = 'assets/data/bmi/bmiagerev.csv';

  static Future<List<_BmiReferenceRow>>? _referenceRows;

  static Future<BmiCalculation> calculate({
    required double heightCm,
    required double weightKg,
    required DateTime birthDate,
    required DateTime measuredAt,
    String? sex,
  }) async {
    if (!heightCm.isFinite ||
        heightCm < minimumHeightCm ||
        heightCm > maximumHeightCm) {
      throw const BmiInputException('bmiHeightInvalid');
    }
    if (!weightKg.isFinite ||
        weightKg < minimumWeightKg ||
        weightKg > maximumWeightKg) {
      throw const BmiInputException('bmiWeightInvalid');
    }

    final heightMeters = heightCm / 100;
    final value = weightKg / (heightMeters * heightMeters);
    if (!value.isFinite || value < 1 || value > 200) {
      throw const BmiInputException('bmiValuesUnrealistic');
    }

    final date = _dateOnly(measuredAt);
    final dob = _dateOnly(birthDate);
    if (dob.isAfter(date)) {
      throw const BmiInputException('bmiBirthDateInvalid');
    }
    final ageMonths = _ageInMonths(dob, date);
    return _forBmi(value, ageMonths, sex);
  }

  static Future<BmiCalculation> fromStored({
    required double bmi,
    required double ageMonths,
    String? sex,
  }) {
    if (!bmi.isFinite ||
        bmi < 1 ||
        bmi > 200 ||
        !ageMonths.isFinite ||
        ageMonths < 0 ||
        ageMonths > 1500) {
      throw const BmiInputException('bmiCalculationUnavailable');
    }
    return _forBmi(bmi, ageMonths, sex);
  }

  static double ageInMonths(DateTime birthDate, DateTime measuredAt) =>
      _ageInMonths(_dateOnly(birthDate), _dateOnly(measuredAt));

  static Future<BmiCalculation> _forBmi(
    double value,
    double ageMonths,
    String? sex,
  ) async {
    final adult = ageMonths >= 240;

    if (adult) {
      final category = value < 18.5
          ? BmiCategory.underweight
          : value < 25
          ? BmiCategory.normal
          : value < 30
          ? BmiCategory.overweight
          : BmiCategory.obese;
      return BmiCalculation(
        bmi: value,
        ageMonths: ageMonths,
        isAdult: true,
        category: category,
        percentile: null,
        gaugeFraction: ((value - 12) / 28).clamp(0.0, 1.0),
      );
    }

    if (ageMonths < 24) {
      return BmiCalculation(
        bmi: value,
        ageMonths: ageMonths,
        isAdult: false,
        category: null,
        percentile: null,
        gaugeFraction: null,
      );
    }
    if (sex != 'male' && sex != 'female') {
      throw const BmiInputException('bmiSexRequired');
    }

    final rows = await (_referenceRows ??= _loadReferenceRows());
    final reference = _referenceFor(rows, ageMonths, sex == 'male' ? 1 : 2);
    if (reference == null || reference.s <= 0 || reference.m <= 0) {
      throw const BmiInputException('bmiReferenceUnavailable');
    }
    final z = reference.l == 0
        ? math.log(value / reference.m) / reference.s
        : (math.pow(value / reference.m, reference.l).toDouble() - 1) /
              (reference.l * reference.s);
    if (!z.isFinite) {
      throw const BmiInputException('bmiCalculationUnavailable');
    }
    final percentile = (_normalCdf(z) * 100).clamp(0.0, 100.0);
    final category = percentile < 5
        ? BmiCategory.underweight
        : percentile < 85
        ? BmiCategory.normal
        : percentile < 95
        ? BmiCategory.overweight
        : BmiCategory.obese;

    return BmiCalculation(
      bmi: value,
      ageMonths: ageMonths,
      isAdult: false,
      category: category,
      percentile: percentile,
      gaugeFraction: percentile / 100,
    );
  }

  static Future<List<_BmiReferenceRow>> _loadReferenceRows() async {
    final csv = await rootBundle.loadString(referenceAsset);
    final rows = <_BmiReferenceRow>[];
    for (final line in csv.split(RegExp(r'\r?\n')).skip(1)) {
      if (line.trim().isEmpty) continue;
      final values = line.split(',');
      if (values.length < 5) continue;
      final sex = int.tryParse(values[0]);
      final age = double.tryParse(values[1]);
      final l = double.tryParse(values[2]);
      final m = double.tryParse(values[3]);
      final s = double.tryParse(values[4]);
      if (sex == null || age == null || l == null || m == null || s == null) {
        continue;
      }
      rows.add(_BmiReferenceRow(sex: sex, ageMonths: age, l: l, m: m, s: s));
    }
    if (rows.isEmpty) {
      throw const BmiInputException('bmiReferenceUnavailable');
    }
    return rows;
  }

  static _BmiLms? _referenceFor(
    List<_BmiReferenceRow> rows,
    double ageMonths,
    int sex,
  ) {
    final matches = rows.where((row) => row.sex == sex).toList();
    if (matches.isEmpty || ageMonths < 24 || ageMonths > 240) return null;
    if (ageMonths <= matches.first.ageMonths) return matches.first.asLms;
    if (ageMonths >= matches.last.ageMonths) return matches.last.asLms;
    for (var i = 1; i < matches.length; i++) {
      final before = matches[i - 1];
      final after = matches[i];
      if (ageMonths <= after.ageMonths) {
        final span = after.ageMonths - before.ageMonths;
        final t = span == 0 ? 0.0 : (ageMonths - before.ageMonths) / span;
        return _BmiLms(
          before.l + (after.l - before.l) * t,
          before.m + (after.m - before.m) * t,
          before.s + (after.s - before.s) * t,
        );
      }
    }
    return null;
  }

  static double _normalCdf(double z) {
    final absolute = z.abs();
    final t = 1 / (1 + .2316419 * absolute);
    final density = .3989422804014327 * math.exp(-absolute * absolute / 2);
    final tail =
        density *
        t *
        (.319381530 +
            t *
                (-.356563782 +
                    t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))));
    return z >= 0 ? 1 - tail : tail;
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  static DateTime _addMonths(DateTime date, int months) {
    final index = date.month - 1 + months;
    final year = date.year + index ~/ 12;
    final month = index % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, math.min(date.day, lastDay));
  }

  static double _ageInMonths(DateTime dob, DateTime measuredAt) {
    var completedMonths =
        (measuredAt.year - dob.year) * 12 + measuredAt.month - dob.month;
    var monthStart = _addMonths(dob, completedMonths);
    if (monthStart.isAfter(measuredAt)) {
      completedMonths--;
      monthStart = _addMonths(dob, completedMonths);
    }
    final nextMonth = _addMonths(dob, completedMonths + 1);
    final monthLength = nextMonth.difference(monthStart).inSeconds;
    final elapsed = measuredAt.difference(monthStart).inSeconds;
    final fraction = monthLength <= 0 ? 0.0 : elapsed / monthLength;
    return completedMonths + fraction.clamp(0.0, 1.0);
  }
}

class _BmiReferenceRow {
  const _BmiReferenceRow({
    required this.sex,
    required this.ageMonths,
    required this.l,
    required this.m,
    required this.s,
  });

  final int sex;
  final double ageMonths;
  final double l;
  final double m;
  final double s;

  _BmiLms get asLms => _BmiLms(l, m, s);
}

class _BmiLms {
  const _BmiLms(this.l, this.m, this.s);
  final double l;
  final double m;
  final double s;
}
