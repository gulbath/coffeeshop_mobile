import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../theme/app_typography.dart';

/// Input form bergaya iOS 18 dengan label opsional, validasi, dukungan angka tabular,
/// serta konstruktor khusus [AppInputField.search] lengkap dengan ikon cari & tombol clear.
class AppInputField extends StatefulWidget {
  const AppInputField({
    super.key,
    this.controller,
    this.label,
    this.hintText,
    this.prefixText,
    this.suffixText,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.isNumeric = false,
    this.maxLines = 1,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
  }) : _isSearch = false;

  /// Konstruktor khusus search bar iOS 18 dengan ikon kaca pembesar dan tombol clear otomatis.
  const AppInputField.search({
    super.key,
    required this.controller,
    this.hintText = 'Cari...',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.enabled = true,
  })  : _isSearch = true,
        label = null,
        prefixText = null,
        suffixText = null,
        prefixIcon = null,
        suffixIcon = null,
        keyboardType = TextInputType.text,
        textCapitalization = TextCapitalization.none,
        textInputAction = TextInputAction.search,
        obscureText = false,
        readOnly = false,
        isNumeric = false,
        maxLines = 1,
        validator = null;

  final TextEditingController? controller;
  final String? label;
  final String? hintText;
  final String? prefixText;
  final String? suffixText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final bool isNumeric;
  final int maxLines;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final bool _isSearch;

  @override
  State<AppInputField> createState() => _AppInputFieldState();
}

class _AppInputFieldState extends State<AppInputField> {
  TextEditingController? _internalController;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_internalController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    if (widget._isSearch) {
      _effectiveController.addListener(_handleSearchTextChange);
    }
  }

  @override
  void didUpdateWidget(covariant AppInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget._isSearch && oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_handleSearchTextChange);
      _effectiveController.addListener(_handleSearchTextChange);
    }
  }

  @override
  void dispose() {
    if (widget._isSearch) {
      widget.controller?.removeListener(_handleSearchTextChange);
    }
    _internalController?.dispose();
    super.dispose();
  }

  void _handleSearchTextChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = widget.isNumeric
        ? AppTypography.numericMedium.copyWith(fontWeight: FontWeight.w500)
        : AppTypography.bodyLarge;

    final effectivePrefixIcon = widget._isSearch
        ? const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.textSecondary,
          )
        : widget.prefixIcon;

    final effectiveSuffixIcon = widget._isSearch
        ? (_effectiveController.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _effectiveController.clear();
                  widget.onChanged?.call('');
                  widget.onClear?.call();
                },
                tooltip: 'Hapus pencarian',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(
                  Icons.cancel_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ))
        : widget.suffixIcon;

    final field = TextFormField(
      controller: _effectiveController,
      keyboardType: widget.keyboardType,
      textCapitalization: widget.textCapitalization,
      textInputAction: widget.textInputAction,
      obscureText: widget.obscureText,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      style: textStyle,
      decoration: InputDecoration(
        hintText: widget.hintText,
        prefixText: widget.prefixText,
        prefixStyle: AppTypography.numericSmall.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
        suffixText: widget.suffixText,
        suffixStyle: AppTypography.numericSmall.copyWith(
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
        prefixIcon: effectivePrefixIcon,
        suffixIcon: effectiveSuffixIcon,
        filled: true,
        fillColor: widget.enabled ? AppColors.surface : AppColors.warmBeige,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 13,
        ),
      ),
    );

    if (widget.label == null || widget.label!.trim().isEmpty) {
      return field;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(widget.label!, style: AppTypography.label),
        const SizedBox(height: 6),
        field,
      ],
    );
  }
}
