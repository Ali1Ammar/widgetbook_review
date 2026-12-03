import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Structured information about the widget at a hit-tested point in a preview.
class WidgetHitInfo {
  const WidgetHitInfo({
    required this.widgetType,
    required this.breadcrumb,
    required this.targetSummary,
    this.widgetKey,
    this.text,
  });

  final String widgetType;
  final String? widgetKey;
  final String? text;
  final String breadcrumb;
  final String targetSummary;

  /// Concise label without the ancestor breadcrumb, e.g. `ElevatedButton "Sign In"`.
  String get shortLabel {
    final buffer = StringBuffer(widgetType);
    if (widgetKey != null && widgetKey!.isNotEmpty) {
      buffer.write('#$widgetKey');
    }
    if (text != null && text!.isNotEmpty) {
      buffer.write(' "$text"');
    }
    return buffer.toString();
  }
}

const Set<String> _layoutWrapperTypes = {
  'Padding',
  'Align',
  'Center',
  'SizedBox',
  'ConstrainedBox',
  'DecoratedBox',
  'Container',
  'ClipRRect',
  'ClipRect',
  'Semantics',
  'ExcludeSemantics',
  'MergeSemantics',
  'RepaintBoundary',
  'Builder',
  'KeyedSubtree',
  'IgnorePointer',
  'AbsorbPointer',
  'MouseRegion',
  'Listener',
  'DefaultTextStyle',
  'AnimatedDefaultTextStyle',
  'DefaultSelectionStyle',
  'DefaultTextHeightBehavior',
  'MediaQuery',
  'Directionality',
  'Theme',
  'AnimatedTheme',
  'CupertinoTheme',
  'IconTheme',
  'AnimatedBuilder',
  'ListenableBuilder',
  'LayoutBuilder',
  'NotificationListener',
  'Focus',
  'FocusScope',
  'FocusableActionDetector',
  'Actions',
  'Shortcuts',
  'GestureDetector',
  'RawGestureDetector',
  'InkResponse',
  'InkWell',
  'Material',
  'PhysicalModel',
  'AnimatedPhysicalModel',
  'PhysicalShape',
  'Transform',
  'Opacity',
  'ColoredBox',
  'FittedBox',
  'FractionallySizedBox',
  'IntrinsicWidth',
  'IntrinsicHeight',
  'ClipOval',
  'ClipPath',
  'OverflowBox',
  'LimitedBox',
  'UnconstrainedBox',
  'Baseline',
  'AspectRatio',
  'AnimatedContainer',
  'AnimatedScale',
  'AnimatedOpacity',
  'AnimatedRotation',
  'AnimatedSlide',
  'AnimatedPositioned',
  'AnimatedAlign',
  'AnimatedPadding',
  'AnimatedSize',
  'AnimatedSwitcher',
  'AnimatedCrossFade',
  'ScaleTransition',
  'FadeTransition',
  'SlideTransition',
  'RotationTransition',
  'SizeTransition',
  'DecoratedBoxTransition',
  'CustomPaint',
  'LayoutId',
  'CustomMultiChildLayout',
  'ScrollNotificationObserver',
  'PrimaryScrollController',
  'HeroControllerScope',
  'Localizations',
  'FocusTraversalGroup',
  'FocusTraversalOrder',
};

/// Inspects the widget tree inside [targetContext] at [globalPosition].
///
/// Works even when [targetContext] is wrapped in an ancestor [IgnorePointer]
/// because hit-testing is invoked directly on [targetContext]'s [RenderBox].
/// Returns `null` if [targetContext] has no laid-out [RenderBox], the point is
/// outside its bounds, no render object is hit, or `debugCreator` is
/// unavailable (e.g. in release builds).
WidgetHitInfo? inspectWidgetAtPoint(
  BuildContext? targetContext,
  Offset globalPosition,
) {
  final renderObject = targetContext?.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) {
    return null;
  }

  final localPosition = renderObject.globalToLocal(globalPosition);
  if (!renderObject.paintBounds.contains(localPosition)) {
    return null;
  }

  final result = BoxHitTestResult();
  renderObject.hitTest(result, position: localPosition);

  Element? deepestElement;
  String? hitParagraphText;

  for (final entry in result.path) {
    final target = entry.target;
    if (hitParagraphText == null && target is RenderParagraph) {
      final snippet = _normalizeTextSnippet(target.text.toPlainText());
      if (snippet != null) {
        hitParagraphText = snippet;
      }
    }
    if (deepestElement == null && target is RenderObject) {
      final creator = target.debugCreator;
      if (creator is DebugCreator) {
        deepestElement = creator.element;
      }
    }
    if (deepestElement != null && hitParagraphText != null) {
      break;
    }
  }

  if (deepestElement == null) {
    return null;
  }

  final chain = <Element>[deepestElement];
  deepestElement.visitAncestorElements((ancestor) {
    if (ancestor == targetContext) {
      return false;
    }
    chain.add(ancestor);
    return true;
  });

  final publicElements = <({Element element, String name})>[];
  final meaningfulElements = <({Element element, String name})>[];

  for (var i = 0; i < chain.length; i++) {
    final element = chain[i];
    final name = _cleanWidgetTypeName(element.widget.runtimeType.toString());
    if (name.isEmpty || name.startsWith('_')) {
      continue;
    }
    // RichText is an internal-feeling implementation detail of Text when Text
    // is its immediate parent; prefer Text in that case.
    if (name == 'RichText' &&
        i + 1 < chain.length &&
        _cleanWidgetTypeName(chain[i + 1].widget.runtimeType.toString()) ==
            'Text') {
      continue;
    }

    publicElements.add((element: element, name: name));
    if (element.widget is! InheritedWidget &&
        !_layoutWrapperTypes.contains(name)) {
      meaningfulElements.add((element: element, name: name));
    }
  }

  if (publicElements.isEmpty) {
    return null;
  }

  final matched = meaningfulElements.isNotEmpty
      ? meaningfulElements.first
      : publicElements.first;

  String? widgetKey;
  for (final item in meaningfulElements) {
    widgetKey = _extractKeyLabel(item.element.widget.key);
    if (widgetKey != null) break;
  }
  widgetKey ??= _extractKeyLabel(matched.element.widget.key);

  final text = hitParagraphText ?? _findDescendantText(matched.element);

  final breadcrumbSource =
      meaningfulElements.isNotEmpty ? meaningfulElements : publicElements;
  final breadcrumbNames = <String>[];
  for (final item in breadcrumbSource.reversed) {
    if (breadcrumbNames.isEmpty || breadcrumbNames.last != item.name) {
      breadcrumbNames.add(item.name);
    }
  }
  final truncatedBreadcrumb = breadcrumbNames.length > 4
      ? breadcrumbNames.sublist(breadcrumbNames.length - 4)
      : breadcrumbNames;
  final breadcrumb = truncatedBreadcrumb.join(' > ');

  final summaryBuffer = StringBuffer(matched.name);
  if (widgetKey != null && widgetKey.isNotEmpty) {
    summaryBuffer.write('#$widgetKey');
  }
  if (text != null && text.isNotEmpty) {
    summaryBuffer.write(' "$text"');
  }
  if (breadcrumb.isNotEmpty && breadcrumb != matched.name) {
    summaryBuffer.write(' ($breadcrumb)');
  }

  return WidgetHitInfo(
    widgetType: matched.name,
    widgetKey: widgetKey,
    text: text,
    breadcrumb: breadcrumb,
    targetSummary: summaryBuffer.toString(),
  );
}

String _cleanWidgetTypeName(String raw) {
  final genericIndex = raw.indexOf('<');
  return genericIndex == -1 ? raw : raw.substring(0, genericIndex);
}

String? _extractKeyLabel(Key? key) {
  if (key is ValueKey) {
    final value = key.value?.toString().trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
  }
  return null;
}

String? _normalizeTextSnippet(String raw) {
  final collapsed = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (collapsed.isEmpty) return null;
  if (collapsed.length <= 40) return collapsed;
  return '${collapsed.substring(0, 37)}...';
}

String? _findDescendantText(Element root) {
  String? found;
  void visit(Element element, int depth) {
    if (found != null || depth > 8) return;
    final widget = element.widget;
    if (widget is Text) {
      final raw = widget.data ?? widget.textSpan?.toPlainText();
      if (raw != null) {
        found = _normalizeTextSnippet(raw);
        if (found != null) return;
      }
    } else if (widget is RichText) {
      found = _normalizeTextSnippet(widget.text.toPlainText());
      if (found != null) return;
    }
    element.visitChildren((child) => visit(child, depth + 1));
  }

  visit(root, 0);
  return found;
}
