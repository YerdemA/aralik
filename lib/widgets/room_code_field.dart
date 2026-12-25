import 'package:flutter/material.dart';

import '../core/duel.dart';

/// The room code as one cell per character, drawn under a single invisible
/// text field, so typing, pasting and screen readers work as usual.
class RoomCodeField extends StatefulWidget {
  const RoomCodeField({
    super.key,
    required this.controller,
    required this.label,
    required this.accent,
    required this.onSubmitted,
    this.errorText,
  });

  static const double height = 54;

  final TextEditingController controller;

  /// What the field is, for screen readers.
  final String label;

  /// Outlines the cell to be typed next.
  final Color accent;
  final VoidCallback onSubmitted;
  final String? errorText;

  @override
  State<RoomCodeField> createState() => _RoomCodeFieldState();
}

class _RoomCodeFieldState extends State<RoomCodeField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = widget.errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: RoomCodeField.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: ListenableBuilder(
                  listenable: Listenable.merge([widget.controller, _focus]),
                  builder: (context, _) => _cells(theme),
                ),
              ),
              Semantics(
                label: widget.label,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  maxLength: roomCodeLength,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  showCursor: false,
                  style: const TextStyle(color: Colors.transparent),
                  onSubmitted: (_) => widget.onSubmitted(),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                    contentPadding: EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _cells(ThemeData theme) {
    final scheme = theme.colorScheme;
    final typed = widget.controller.text.toUpperCase().characters.toList();
    final next = typed.length.clamp(0, roomCodeLength - 1);
    return Row(
      spacing: 6,
      children: [
        for (var i = 0; i < roomCodeLength; i++)
          Expanded(
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: theme.cardTheme.color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  width: _focus.hasFocus && i == next ? 2.5 : 1.5,
                  color: widget.errorText != null
                      ? scheme.error
                      : _focus.hasFocus && i == next
                      ? widget.accent
                      : scheme.outlineVariant,
                ),
              ),
              child: FittedBox(
                child: Text(
                  i < typed.length ? typed[i] : '',
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
