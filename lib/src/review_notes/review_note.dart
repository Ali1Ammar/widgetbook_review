enum ReviewSeverity {
  issue,
  tweak,
  question;

  static ReviewSeverity fromName(String? value) {
    return ReviewSeverity.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ReviewSeverity.issue,
    );
  }
}

enum ReviewStatus {
  unreviewed,
  approved,
  needsFix,
  resolved;

  static ReviewStatus fromName(String? value, {bool hasText = false}) {
    if (value != null) {
      for (final status in ReviewStatus.values) {
        if (status.name == value) return status;
      }
    }
    return hasText ? ReviewStatus.needsFix : ReviewStatus.unreviewed;
  }
}

class ReviewPin {
  const ReviewPin({
    required this.x,
    required this.y,
    this.themeLabel = '',
    this.note = '',
    this.target = '',
  });

  final double x;
  final double y;
  final String themeLabel;
  final String note;
  final String target;

  ReviewPin copyWith({
    double? x,
    double? y,
    String? themeLabel,
    String? note,
    String? target,
  }) {
    return ReviewPin(
      x: x ?? this.x,
      y: y ?? this.y,
      themeLabel: themeLabel ?? this.themeLabel,
      note: note ?? this.note,
      target: target ?? this.target,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'x': x,
      'y': y,
      'themeLabel': themeLabel,
      if (note.isNotEmpty) 'note': note,
      if (target.isNotEmpty) 'target': target,
    };
  }

  static ReviewPin? fromJson(Map<String, dynamic> json) {
    final x = json['x'];
    final y = json['y'];
    if (x is! num || y is! num) return null;
    final themeLabel = json['themeLabel'];
    final note = json['note'];
    final target = json['target'];
    return ReviewPin(
      x: x.toDouble().clamp(0.0, 1.0),
      y: y.toDouble().clamp(0.0, 1.0),
      themeLabel: themeLabel is String ? themeLabel : '',
      note: note is String ? note : '',
      target: target is String ? target : '',
    );
  }
}

class ReviewNote {
  const ReviewNote({
    required this.storyKey,
    required this.componentName,
    required this.storyName,
    required this.severity,
    this.status = ReviewStatus.needsFix,
    this.pins = const [],
    required this.modeSummary,
    required this.updatedAt,
  });

  final String storyKey;
  final String componentName;
  final String storyName;
  final ReviewSeverity severity;
  final ReviewStatus status;
  final List<ReviewPin> pins;
  final String modeSummary;
  final DateTime updatedAt;

  bool get isEmptyRecord =>
      pins.isEmpty && status == ReviewStatus.unreviewed;

  ReviewNote copyWith({
    String? storyKey,
    String? componentName,
    String? storyName,
    ReviewSeverity? severity,
    ReviewStatus? status,
    List<ReviewPin>? pins,
    String? modeSummary,
    DateTime? updatedAt,
  }) {
    return ReviewNote(
      storyKey: storyKey ?? this.storyKey,
      componentName: componentName ?? this.componentName,
      storyName: storyName ?? this.storyName,
      severity: severity ?? this.severity,
      status: status ?? this.status,
      pins: pins ?? this.pins,
      modeSummary: modeSummary ?? this.modeSummary,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'storyKey': storyKey,
      'componentName': componentName,
      'storyName': storyName,
      'severity': severity.name,
      'status': status.name,
      'pins': pins.map((p) => p.toJson()).toList(),
      'modeSummary': modeSummary,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  static ReviewNote? fromJson(Map<String, dynamic> json) {
    final storyKey = json['storyKey'];
    if (storyKey is! String) return null;

    final updatedRaw = json['updatedAt'];
    final updatedAt = updatedRaw is String
        ? DateTime.tryParse(updatedRaw) ?? DateTime.now().toUtc()
        : DateTime.now().toUtc();

    final rawPins = json['pins'];
    final pins = <ReviewPin>[];
    if (rawPins is List) {
      for (final item in rawPins) {
        if (item is Map) {
          final parsed = ReviewPin.fromJson(Map<String, dynamic>.from(item));
          if (parsed != null) pins.add(parsed);
        }
      }
    }

    final componentName = json['componentName'];
    final storyName = json['storyName'];
    final severity = json['severity'];
    final status = json['status'];
    final modeSummary = json['modeSummary'];

    return ReviewNote(
      storyKey: storyKey,
      componentName: componentName is String ? componentName : '',
      storyName: storyName is String ? storyName : '',
      severity: ReviewSeverity.fromName(severity is String ? severity : null),
      status: ReviewStatus.fromName(
        status is String ? status : null,
        hasText: pins.isNotEmpty,
      ),
      pins: List.unmodifiable(pins),
      modeSummary: modeSummary is String ? modeSummary : '',
      updatedAt: updatedAt,
    );
  }
}
