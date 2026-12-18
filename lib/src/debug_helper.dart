import 'package:black_hole_flutter/black_hole_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'utils/level_selector.dart';

class DebugHelper extends StatelessWidget {
  const DebugHelper({
    super.key,
    required this.title,
    this.actions = const [],
    required this.child,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final Widget title;
  final List<Widget> actions;

  final Widget child;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle(
                  style: context.textTheme.titleMedium!,
                  // Screen readers and UI agents jump between helpers by
                  // their titles.
                  child: Semantics(container: true, header: true, child: title),
                ),
              ),
              ...actions,
            ],
          ),
        ),
        const SizedBox(height: 8),
        // A node of its own reads plain text after the title, not before it.
        Padding(
          padding: contentPadding,
          child: Semantics(container: true, child: child),
        ),
      ],
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty('contentPadding', contentPadding));
  }
}

/// A [DebugHelper] that displays a [Stream] of [DiagnosticsNode]s and allows
/// the user to filter them.
///
/// Release builds strip the `toString` of Flutter types like [Size]. Pass such
/// values preformatted, for example as a [StringProperty].
class DiagnosticsBasedDebugHelper extends StatefulWidget {
  const DiagnosticsBasedDebugHelper({
    super.key,
    required this.title,
    required this.diagnosticsStream,
    this.selectable = false,
  });

  final Widget title;
  final Stream<List<DiagnosticsNode>> diagnosticsStream;

  /// Whether the rows can be selected, for example to copy a value.
  final bool selectable;

  @override
  State<DiagnosticsBasedDebugHelper> createState() =>
      _DiagnosticsBasedDebugHelperState();
  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty('diagnosticsStream', diagnosticsStream));
    properties.add(
      FlagProperty('selectable', value: selectable, ifTrue: 'selectable'),
    );
  }
}

class _DiagnosticsBasedDebugHelperState
    extends State<DiagnosticsBasedDebugHelper> {
  var _minLevel = DiagnosticLevel.debug;

  @override
  Widget build(BuildContext context) {
    final subject = switch (widget.title) {
      Text(:final data) => data,
      _ => null,
    };
    return DebugHelper(
      title: widget.title,
      actions: [
        DiagnosticLevelSelector(
          subject: subject,
          value: _minLevel,
          onSelected: (level) => setState(() => _minLevel = level),
        ),
      ],
      child: StreamBuilder<List<DiagnosticsNode>>(
        stream: widget.diagnosticsStream,
        builder: (context, snapshot) {
          final error = snapshot.error;
          if (error != null) {
            assert(() {
              // ignore: avoid_print
              print('Error in debug helper: $error\n${snapshot.stackTrace!}');
              return true;
            }());

            return Center(child: Text('$error\n${snapshot.stackTrace!}'));
          }

          final nodes = snapshot.data;
          if (nodes == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final text = nodes
              .where((it) => it.level.index >= _minLevel.index)
              .map(_render)
              .join('\n');
          if (text.isEmpty) {
            return Center(
              child: Text('Empty', style: context.textTheme.bodySmall),
            );
          }
          if (!widget.selectable) return Text(text);
          // A selectable text reads as a field, which needs a name.
          return Semantics(label: subject, child: SelectableText(text));
        },
      ),
    );
  }

  /// Renders [node] with its visible properties and children below it.
  ///
  /// [DiagnosticsNode.toStringDeep] renders nothing outside debug mode, and
  /// [DiagnosticsNode.isFiltered] filters everything in release mode.
  String _render(DiagnosticsNode node, [String indent = '']) {
    final name = node.showName ? node.name : null;
    final description = node.toDescription();
    final line = [
      if (name != null && name.isNotEmpty)
        node.showSeparator && description.isNotEmpty ? '$name:' : name,
      if (description.isNotEmpty) description,
    ].join(' ');
    return [
      '$indent$line',
      for (final child in [...node.getProperties(), ...node.getChildren()])
        if (child.level.index >= _minLevel.index) _render(child, '$indent  '),
    ].join('\n');
  }
}
