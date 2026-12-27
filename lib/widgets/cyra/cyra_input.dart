import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

/// A premium cybernetic text field / search input with an animated neon focus border,
/// glass background, and integrated clear action.
class CyraTextField extends StatefulWidget {
  const CyraTextField({
    super.key,
    this.controller,
    this.hintText,
    this.labelText,
    this.errorText,
    this.autofillHints,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    this.accent,
    this.keyboardType,
    this.obscureText = false,
    this.autofocus = false,
    this.showClearButton = true,
    this.focusNode,
  });

  final TextEditingController? controller;
  final String? hintText;
  final String? labelText;
  final String? errorText;
  final Iterable<String>? autofillHints;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Color? accent;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool autofocus;
  final bool showClearButton;
  final FocusNode? focusNode;

  @override
  State<CyraTextField> createState() => _CyraTextFieldState();
}

class _CyraTextFieldState extends State<CyraTextField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _isFocused = false;
  bool _hasText = false;
  bool _obscureVisible = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _focusNode = widget.focusNode ?? FocusNode();

    _focusNode.addListener(_onFocusChange);
    _controller.addListener(_onTextChange);
    _hasText = _controller.text.isNotEmpty;
  }

  void _onFocusChange() {
    setState(() {
      _isFocused = _focusNode.hasFocus;
    });
  }

  void _onTextChange() {
    final hasText = _controller.text.isNotEmpty;
    if (hasText != _hasText) {
      setState(() {
        _hasText = hasText;
      });
    }
  }

  @override
  void dispose() {
    if (widget.focusNode == null) _focusNode.dispose();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rawAccent = widget.accent ?? AppTheme.accessibleBlue;
    final effectiveAccent = AppTheme.ensureContrast(
      rawAccent,
      Colors.white,
      minRatio: 4.5,
    );

    return AnimatedContainer(
      duration: AppMotion.adapt(context, AppMotion.fast),
      curve: AppMotion.standard,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isFocused ? effectiveAccent : const Color(0xFF7A7A80),
          width: _isFocused ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
          if (_isFocused)
            BoxShadow(
              color: effectiveAccent.withValues(alpha: 0.12),
              blurRadius: 12,
              spreadRadius: -2,
            ),
        ],
      ),
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        keyboardType: widget.keyboardType,
        autofillHints: widget.autofillHints,
        obscureText: widget.obscureText && !_obscureVisible,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        style: const TextStyle(
          color: AppTheme.shellText,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        cursorColor: effectiveAccent,
        decoration: InputDecoration(
          hintText: widget.hintText,
          labelText: widget.labelText,
          errorText: widget.errorText,
          hintStyle: const TextStyle(color: AppTheme.shellMuted, fontSize: 14),
          labelStyle: TextStyle(
            color: _isFocused ? effectiveAccent : AppTheme.shellMuted,
            fontSize: 14,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
          border: InputBorder.none,
          focusedBorder: InputBorder.none,
          enabledBorder: InputBorder.none,
          prefixIcon: widget.prefixIcon != null
              ? Icon(
                  widget.prefixIcon,
                  size: 20,
                  color: _isFocused ? effectiveAccent : AppTheme.shellMuted,
                )
              : null,
          suffixIcon: widget.obscureText
              ? Semantics(
                  toggled: _obscureVisible,
                  child: IconButton(
                    tooltip: _obscureVisible
                        ? 'Hide password'.tr(context)
                        : 'Show password'.tr(context),
                    icon: Icon(
                      _obscureVisible
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 18,
                    ),
                    color: AppTheme.shellMuted,
                    onPressed: () {
                      HapticService.selection();
                      setState(() => _obscureVisible = !_obscureVisible);
                    },
                  ),
                )
              : widget.showClearButton && _hasText
              ? IconButton(
                  tooltip: 'Clear text'.tr(context),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: AppTheme.shellMuted,
                  onPressed: () {
                    HapticService.selection();
                    _controller.clear();
                    widget.onChanged?.call('');
                  },
                )
              : widget.suffixIcon,
        ),
      ),
    );
  }
}
