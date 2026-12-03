import 'package:flutter/widgets.dart';
import 'package:widgetbook/widgetbook.dart';

enum ScrollGalleryFilter { screens, catalog, all }

enum ScrollStatusFilter { all, needsFix, unreviewed }

class ScrollModeSettings {
  const ScrollModeSettings({
    this.filter = ScrollGalleryFilter.screens,
    this.statusFilter = ScrollStatusFilter.all,
  });

  final ScrollGalleryFilter filter;
  final ScrollStatusFilter statusFilter;
}

class ScrollModeAddon extends Addon<ScrollModeSettings> {
  ScrollModeAddon({
    super.initialValue = const ScrollModeSettings(),
  }) : super(name: 'Scroll mode');

  late final _categoryField = ObjectSegmentedField<ScrollGalleryFilter>(
    name: 'category',
    values: ScrollGalleryFilter.values,
    initialValue: initialValue.filter,
    labelBuilder: (v) => v.name,
  );

  late final _statusField = ObjectSegmentedField<ScrollStatusFilter>(
    name: 'status',
    values: ScrollStatusFilter.values,
    initialValue: initialValue.statusFilter,
    labelBuilder: (v) => v.name,
  );

  @override
  List<Field> get fields => [
        _categoryField,
        _statusField,
      ];

  @override
  ScrollModeSettings valueFromQueryGroup(QueryGroup? group) {
    return ScrollModeSettings(
      filter: _categoryField.valueFrom(group),
      statusFilter: _statusField.valueFrom(group),
    );
  }

  @override
  QueryGroup valueToQueryGroup(ScrollModeSettings value) {
    return QueryGroup({
      _categoryField.name: _categoryField.toParam(value.filter),
      _statusField.name: _statusField.toParam(value.statusFilter),
    });
  }

  @override
  Widget apply(
    BuildContext context,
    Widget child,
    ScrollModeSettings setting,
  ) {
    return child;
  }
}
