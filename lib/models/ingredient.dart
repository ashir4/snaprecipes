/// Model representing a recipe ingredient with numeric quantities and units for scaling.
class Ingredient {
  final String name;
  final double metricAmount;
  final String metricUnit;
  final double usAmount;
  final String usUnit;

  const Ingredient({
    required this.name,
    required this.metricAmount,
    required this.metricUnit,
    required this.usAmount,
    required this.usUnit,
  });

  String get amountMetric => _formatMetric(metricAmount, metricUnit);
  String get amountUS => _formatUS(usAmount, usUnit);

  /// Scales the ingredient based on the selected servings vs base servings,
  /// formatting the result neatly.
  String formatAmount({
    required int servings,
    required int baseServings,
    required bool isUS,
  }) {
    final scale = servings / (baseServings > 0 ? baseServings : 1);
    if (isUS) {
      final scaled = usAmount * scale;
      return _formatUS(scaled, usUnit);
    } else {
      final scaled = metricAmount * scale;
      return _formatMetric(scaled, metricUnit);
    }
  }

  static String _formatMetric(double value, String unit) {
    if (value <= 0) return unit;
    String numStr;
    if (value == value.roundToDouble()) {
      numStr = value.round().toString();
    } else {
      numStr = value.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
    }
    return unit.isEmpty ? numStr : '$numStr $unit';
  }

  static String _formatUS(double value, String unit) {
    if (value <= 0) return unit;
    final formattedNum = _formatFraction(value);
    return unit.isEmpty ? formattedNum : '$formattedNum $unit';
  }

  static String _formatFraction(double value) {
    final whole = value.floor();
    final fraction = value - whole;

    String fracStr = '';
    if ((fraction - 0.125).abs() < 0.04) {
      fracStr = '1/8';
    } else if ((fraction - 0.25).abs() < 0.04) {
      fracStr = '1/4';
    } else if ((fraction - 0.333).abs() < 0.05) {
      fracStr = '1/3';
    } else if ((fraction - 0.5).abs() < 0.04) {
      fracStr = '1/2';
    } else if ((fraction - 0.666).abs() < 0.05) {
      fracStr = '2/3';
    } else if ((fraction - 0.75).abs() < 0.04) {
      fracStr = '3/4';
    } else if (fraction >= 0.96) {
      return (whole + 1).toString();
    } else if (fraction < 0.04) {
      return whole.toString();
    } else {
      return value.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
    }

    if (whole == 0) {
      return fracStr;
    } else {
      return '$whole $fracStr';
    }
  }

  Ingredient copyWith({
    String? name,
    double? metricAmount,
    String? metricUnit,
    double? usAmount,
    String? usUnit,
  }) {
    return Ingredient(
      name: name ?? this.name,
      metricAmount: metricAmount ?? this.metricAmount,
      metricUnit: metricUnit ?? this.metricUnit,
      usAmount: usAmount ?? this.usAmount,
      usUnit: usUnit ?? this.usUnit,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'metricAmount': metricAmount,
      'metricUnit': metricUnit,
      'usAmount': usAmount,
      'usUnit': usUnit,
    };
  }

  factory Ingredient.fromMap(Map<String, dynamic> map) {
    return Ingredient(
      name: map['name'] as String? ?? '',
      metricAmount: (map['metricAmount'] as num?)?.toDouble() ?? 0.0,
      metricUnit: map['metricUnit'] as String? ?? '',
      usAmount: (map['usAmount'] as num?)?.toDouble() ?? 0.0,
      usUnit: map['usUnit'] as String? ?? '',
    );
  }

  @override
  String toString() => 'Ingredient(name: $name, metric: $amountMetric, US: $amountUS)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Ingredient &&
        other.name == name &&
        other.metricAmount == metricAmount &&
        other.metricUnit == metricUnit &&
        other.usAmount == usAmount &&
        other.usUnit == usUnit;
  }

  @override
  int get hashCode => Object.hash(name, metricAmount, metricUnit, usAmount, usUnit);
}
