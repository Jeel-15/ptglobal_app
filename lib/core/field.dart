import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// The one text field of the app's forms: same look, and the keyboard always
/// does something useful (next field, or done on the last one).
///
/// - [action] defaults to "next"; pass `TextInputAction.done` on the last field
///   of a form, and [onSubmitted] to act on it.
/// - [digits] keeps only 0-9 and cuts at that length (phone, PIN, OTP).
/// - [obscure] shows a Show / Hide button.
/// - [labelAbove] puts the label over the box instead of floating in it.
class PtgField extends StatefulWidget {
  const PtgField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboard,
    this.action,
    this.autofill,
    this.errorText,
    this.hint,
    this.digits,
    this.obscure = false,
    this.enabled = true,
    this.lines = 1,
    this.labelAbove = false,
    this.capitalization = TextCapitalization.none,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.prefix,
    this.formatters,
    this.bottom = 12,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final Iterable<String>? autofill;
  final String? errorText;
  final String? hint;
  final int? digits;
  final bool obscure;
  final bool enabled;

  /// More than 1 makes a growing multi-line box (max 8 lines).
  final int lines;
  final bool labelAbove;
  final TextCapitalization capitalization;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? prefix;
  final List<TextInputFormatter>? formatters;
  final double bottom;

  @override
  State<PtgField> createState() => _PtgFieldState();
}

class _PtgFieldState extends State<PtgField> {
  bool _show = false;

  static OutlineInputBorder _border(Color c, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: c, width: w),
  );

  @override
  Widget build(BuildContext context) {
    final multi = widget.lines > 1;
    final field = TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      obscureText: widget.obscure && !_show,
      keyboardType: multi ? TextInputType.multiline : widget.keyboard,
      textInputAction:
          widget.action ??
          (multi ? TextInputAction.newline : TextInputAction.next),
      textCapitalization: widget.capitalization,
      autofillHints: widget.autofill,
      autocorrect:
          !widget.obscure && widget.keyboard != TextInputType.emailAddress,
      enableSuggestions: !widget.obscure,
      minLines: widget.lines,
      maxLines: multi ? 8 : 1,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      inputFormatters:
          widget.formatters ??
          (widget.digits == null
              ? null
              : [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.digits),
                ]),
      style: PtgText.body(15.5, weight: 700),
      decoration: InputDecoration(
        labelText: widget.labelAbove ? null : widget.label,
        alignLabelWithHint: multi,
        hintText: widget.hint,
        errorText: widget.errorText,
        errorMaxLines: 3,
        filled: true,
        fillColor: widget.enabled ? Colors.white : Ptg.tintNavy,
        prefixIcon: widget.prefix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        suffixIcon: widget.obscure
            ? IconButton(
                tooltip: _show ? 'Hide password' : 'Show password',
                icon: Icon(
                  _show
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: Ptg.muted,
                ),
                onPressed: () => setState(() => _show = !_show),
              )
            : null,
        border: _border(Ptg.line, 1.5),
        enabledBorder: _border(Ptg.line, 1.5),
        disabledBorder: _border(Ptg.line, 1.5),
        focusedBorder: _border(Ptg.teal, 2),
        errorBorder: _border(Ptg.danger, 1.5),
        focusedErrorBorder: _border(Ptg.danger, 2),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: widget.bottom),
      child: widget.labelAbove
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.label,
                  style: PtgText.body(13, color: Ptg.muted, weight: 800),
                ),
                const SizedBox(height: 6),
                field,
              ],
            )
          : field,
    );
  }
}
