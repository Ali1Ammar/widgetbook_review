import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';

class DualThemeAddon extends Addon<bool> {
  DualThemeAddon({
    required this.lightTheme,
    required this.darkTheme,
    super.initialValue = true,
  }) : super(name: 'Dual theme');

  final ThemeData lightTheme;
  final ThemeData darkTheme;

  late final BooleanField _enabledField = BooleanField(
    name: 'enabled',
    initialValue: initialValue,
  );

  @override
  List<Field> get fields => [_enabledField];

  @override
  bool valueFromQueryGroup(QueryGroup? group) =>
      _enabledField.valueFrom(group);

  @override
  QueryGroup valueToQueryGroup(bool value) => QueryGroup({
        _enabledField.name: _enabledField.toParam(value),
      });

  @override
  Widget apply(BuildContext context, Widget child, bool setting) {
    final state = WidgetbookState.maybeOf(context);
    return buildWithPreviewMode(
      previewMode: state == null || state.previewMode,
      enabled: setting,
      child: child,
    );
  }

  Widget buildWithPreviewMode({
    required bool previewMode,
    required bool enabled,
    required Widget child,
  }) {
    if (previewMode || !enabled) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxItemWidth = constraints.hasBoundedWidth
            ? ((constraints.maxWidth - 56) / 2).clamp(430.0, double.infinity)
            : 430.0;
        final maxItemHeight = constraints.hasBoundedHeight
            ? (constraints.maxHeight - 80).clamp(240.0, double.infinity)
            : 800.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ThemedPreview(
                  label: 'Light',
                  theme: lightTheme,
                  maxWidth: maxItemWidth,
                  maxHeight: maxItemHeight,
                  child: child,
                ),
                const SizedBox(width: 24),
                _ThemedPreview(
                  label: 'Dark',
                  theme: darkTheme,
                  maxWidth: maxItemWidth,
                  maxHeight: maxItemHeight,
                  child: child,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ThemedPreview extends StatelessWidget {
  const _ThemedPreview({
    required this.label,
    required this.theme,
    required this.maxWidth,
    required this.maxHeight,
    required this.child,
  });

  final String label;
  final ThemeData theme;
  final double maxWidth;
  final double maxHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxWidth,
            maxHeight: maxHeight,
          ),
          child: Theme(
            data: theme,
            child: ColoredBox(
              color: theme.scaffoldBackgroundColor,
              child: DefaultTextStyle(
                style: theme.textTheme.bodyMedium!,
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
