import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';

class TermDialogResult {
  const TermDialogResult({
    required this.rawText,
    this.binderName = '',
    this.parsedExpr,
    this.parsedArgs,
  });

  final String rawText;
  final String binderName;
  final SafeTerm? parsedExpr;
  final List<SafeTerm>? parsedArgs;
}

/// Interactive expression / argument / `have` / `intro` dialog.
/// Owns its controllers and [FocusNode] inside [State] so dialog pop
/// animations never access disposed controllers.
Future<TermDialogResult?> showTermInputDialog({
  required BuildContext context,
  required String title,
  required String subtitle,
  required ProofAppViewModel vm,
  StateSnapshot? snapshot,
  String? statementBanner,
  String initialValue = '',
  String hintText = 'e.g. a + b or h',
  String submitLabel = 'Add Block',
  bool allowEmpty = false,
  bool multiArgMode = false,
  bool binderOnlyMode = false,
  bool showBinderNameField = false,
  String initialBinderName = '',
  bool includeRules = true,
  bool includeAssumptions = true,
  bool includeObjects = true,
  bool includeOperators = true,
}) {
  return showDialog<TermDialogResult>(
    context: context,
    builder: (_) => _TermInputDialog(
      title: title,
      subtitle: subtitle,
      statementBanner: statementBanner,
      vm: vm,
      snapshot: snapshot,
      initialValue: initialValue,
      hintText: hintText,
      submitLabel: submitLabel,
      allowEmpty: allowEmpty,
      multiArgMode: multiArgMode,
      binderOnlyMode: binderOnlyMode,
      showBinderNameField: showBinderNameField,
      initialBinderName: initialBinderName,
      includeRules: includeRules,
      includeAssumptions: includeAssumptions,
      includeObjects: includeObjects,
      includeOperators: includeOperators,
    ),
  );
}

class _TermInputDialog extends StatefulWidget {
  const _TermInputDialog({
    required this.title,
    required this.subtitle,
    required this.vm,
    this.snapshot,
    this.statementBanner,
    required this.initialValue,
    required this.hintText,
    required this.submitLabel,
    required this.allowEmpty,
    required this.multiArgMode,
    required this.binderOnlyMode,
    required this.showBinderNameField,
    required this.initialBinderName,
    required this.includeRules,
    required this.includeAssumptions,
    required this.includeObjects,
    required this.includeOperators,
  });

  final String title;
  final String subtitle;
  final String? statementBanner;
  final ProofAppViewModel vm;
  final StateSnapshot? snapshot;
  final String initialValue;
  final String hintText;
  final String submitLabel;
  final bool allowEmpty;
  final bool multiArgMode;
  final bool binderOnlyMode;
  final bool showBinderNameField;
  final String initialBinderName;
  final bool includeRules;
  final bool includeAssumptions;
  final bool includeObjects;
  final bool includeOperators;

  @override
  State<_TermInputDialog> createState() => _TermInputDialogState();
}

class _TermInputDialogState extends State<_TermInputDialog> {
  late final TextEditingController _exprCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ruleFilterCtrl;
  final FocusNode _exprFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _exprCtrl = TextEditingController(text: widget.initialValue);
    _nameCtrl = TextEditingController(text: widget.initialBinderName);
    _ruleFilterCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _exprFocus.dispose();
    _exprCtrl.dispose();
    _nameCtrl.dispose();
    _ruleFilterCtrl.dispose();
    super.dispose();
  }

  /// Inserts [tok] at the active cursor selection without injecting a stray
  /// space before `)` or after `(`, then restores keyboard focus to the field
  /// so pressing Enter submits immediately.
  void _insertToken(String tok) {
    final text = _exprCtrl.text;
    final sel = _exprCtrl.selection;
    final start = sel.isValid && sel.start >= 0 ? sel.start : text.length;
    final end = sel.isValid && sel.end >= start ? sel.end : start;

    final before = text.substring(0, start);
    final after = text.substring(end);

    final needLeadSpace = before.isNotEmpty &&
        !before.endsWith(' ') &&
        !before.endsWith('(') &&
        tok != ')';
    final needTrailSpace = after.isNotEmpty &&
        !after.startsWith(' ') &&
        !after.startsWith(')') &&
        tok != '(';

    final inserted =
        '${needLeadSpace ? ' ' : ''}$tok${needTrailSpace ? ' ' : ''}';
    final nextText = '$before$inserted$after';
    final cursorOffset = before.length + (needLeadSpace ? 1 : 0) + tok.length;

    setState(() {
      _exprCtrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: cursorOffset),
      );
    });
    _exprFocus.requestFocus();
  }

  String _diagnoseExprFailure(String trimmed) {
    var depth = 0;
    for (var i = 0; i < trimmed.length; i++) {
      final ch = trimmed[i];
      if (ch == '(') {
        depth++;
      } else if (ch == ')') {
        depth--;
        if (depth < 0) {
          return 'Extra closing ")" found. Check matching parentheses.';
        }
      }
    }
    if (depth > 0) {
      return 'Unclosed "(" found. Add $depth closing ")".';
    }
    if (trimmed.contains('()')) {
      return 'Empty parentheses "()" are not a valid term.';
    }
    if (trimmed.contains(':=') || trimmed.contains('=')) {
      return 'Enter a proof term or expression rather than an equation ("=" or ":=").';
    }
    return 'Could not parse term. Check parentheses, spacing, or unsupported symbols.';
  }

  ({
    bool valid,
    String? preview,
    String? error,
    String? binderError,
    SafeTerm? expr,
    List<SafeTerm>? args,
  }) _validate() {
    String? binderError;
    if (widget.showBinderNameField) {
      final binderTrimmed = _nameCtrl.text.trim();
      if (binderTrimmed.isNotEmpty &&
          !SafeTerm.isSafeUserBinder(binderTrimmed)) {
        binderError =
            'Fact name must be a valid identifier (no spaces, leading _, or Lean keywords).';
      }
    }

    final trimmed = _exprCtrl.text.trim();
    if (trimmed.isEmpty) {
      return (
        valid: widget.allowEmpty && binderError == null,
        preview: null,
        error: null,
        binderError: binderError,
        expr: null,
        args: const <SafeTerm>[],
      );
    }

    if (widget.binderOnlyMode) {
      if (!SafeTerm.isSafeUserBinder(trimmed)) {
        return (
          valid: false,
          preview: null,
          error:
              'Use a single variable name (letters, digits, _, \', or Greek; no leading _ or Lean keywords like rfl/sorry).',
          binderError: binderError,
          expr: null,
          args: null,
        );
      }
      return (
        valid: binderError == null,
        preview: 'Variable name: $trimmed',
        error: null,
        binderError: binderError,
        expr: null,
        args: null,
      );
    }

    if (widget.multiArgMode) {
      final args = TreeOps.parseArgList(trimmed);
      if (args == null) {
        return (
          valid: false,
          preview: null,
          error: _diagnoseExprFailure(trimmed),
          binderError: binderError,
          expr: null,
          args: null,
        );
      }
      final joined = args.map((a) => a.format(parenthesize: true)).join(' · ');
      return (
        valid: binderError == null,
        preview: '${args.length} arg${args.length == 1 ? '' : 's'}: $joined',
        error: null,
        binderError: binderError,
        expr: null,
        args: args,
      );
    }

    final expr = TreeOps.parseSimpleExpr(trimmed);
    if (expr == null) {
      return (
        valid: false,
        preview: null,
        error: _diagnoseExprFailure(trimmed),
        binderError: binderError,
        expr: null,
        args: null,
      );
    }
    return (
      valid: binderError == null,
      preview: 'Parsed term: ${expr.format()}',
      error: null,
      binderError: binderError,
      expr: expr,
      args: null,
    );
  }

  void _submit() {
    final v = _validate();
    if (!v.valid) return;
    Navigator.of(context).pop(
      TermDialogResult(
        rawText: _exprCtrl.text.trim(),
        binderName: _nameCtrl.text.trim(),
        parsedExpr: v.expr,
        parsedArgs: v.args,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.snapshot ?? widget.vm.activeSnapshot;
    final lv = widget.vm.activeLevel;
    final pack = widget.vm.activePack;
    final rules = widget.vm.ruleMap;
    final validation = _validate();
    final filter = _ruleFilterCtrl.text.trim().toLowerCase();

    final visibleRules = (lv?.allowedRules ?? const <String>[]).where((r) {
      if (filter.isEmpty) return true;
      final meta = rules[r];
      return r.toLowerCase().contains(filter) ||
          (meta?.label.toLowerCase().contains(filter) ?? false) ||
          (meta?.statement.toLowerCase().contains(filter) ?? false);
    }).toList();

    final isNumericPack = pack?.id == 'nng4' ||
        pack?.id == 'linalg' ||
        pack?.id == 'real_analysis';
    final opChips = <String>[
      ...(pack?.operators ?? const <String>[]),
      if (isNumericPack) ...const ['0', '1'],
      if (pack?.id == 'real_analysis') 'ε',
      '(',
      ')',
    ];

    return AlertDialog(
      title: Text(
        widget.title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  color: ScratchPalette.inkMuted,
                ),
              ),
              if (widget.statementBanner != null &&
                  widget.statementBanner!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: ScratchPalette.surfaceMuted,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ScratchPalette.borderLight),
                  ),
                  child: SelectableText(
                    widget.statementBanner!,
                    style: mathMonoStyle.copyWith(
                      fontSize: 12.5,
                      color: ScratchPalette.inkDark,
                    ),
                  ),
                ),
              ],
              if (widget.showBinderNameField) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _nameCtrl,
                  style: mathMonoStyle.copyWith(fontSize: 13.5),
                  decoration: InputDecoration(
                    labelText: 'New fact name (leave blank for auto-name)',
                    hintText: 'e.g. h1, hem, hN (optional)',
                    errorText: validation.binderError,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _exprCtrl,
                focusNode: _exprFocus,
                autofocus: true,
                style: mathMonoStyle.copyWith(fontSize: 14),
                decoration: InputDecoration(
                  hintText: widget.hintText,
                  suffixIcon: _exprCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            setState(_exprCtrl.clear);
                            _exprFocus.requestFocus();
                          },
                        ),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 6),
              if (_exprCtrl.text.trim().isNotEmpty)
                Row(
                  children: [
                    Icon(
                      validation.error == null
                          ? Icons.check_circle_outline_rounded
                          : Icons.error_outline_rounded,
                      size: 16,
                      color: validation.error == null
                          ? ScratchPalette.finishFill
                          : ScratchPalette.errorInk,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        validation.error ?? (validation.preview ?? 'Ready'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: validation.error == null
                              ? ScratchPalette.successInk
                              : ScratchPalette.errorInk,
                        ),
                      ),
                    ),
                  ],
                ),
              if (widget.includeObjects && snap.objects.isNotEmpty) ...[
                const SizedBox(height: 12),
                const _ChipSectionTitle('OBJECTS'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final obj in snap.objects)
                      ActionChip(
                        label: Text(
                          obj.name,
                          style: mathMonoStyle.copyWith(fontSize: 12.5),
                        ),
                        tooltip: '${obj.name} : ${obj.type}',
                        onPressed: () => _insertToken(obj.name),
                      ),
                  ],
                ),
              ],
              if (widget.includeAssumptions && snap.assumptions.isNotEmpty) ...[
                const SizedBox(height: 10),
                const _ChipSectionTitle('ASSUMPTIONS'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final h in snap.assumptions)
                      ActionChip(
                        backgroundColor: ScratchPalette.assumptionFill
                            .withValues(alpha: 0.1),
                        side: BorderSide(
                          color: ScratchPalette.assumptionFill
                              .withValues(alpha: 0.28),
                        ),
                        tooltip: '${h.name} : ${h.prop}',
                        label: Text(
                          h.name,
                          style: mathMonoBoldStyle.copyWith(
                            fontSize: 12.2,
                            color: ScratchPalette.assumptionBorder,
                          ),
                        ),
                        onPressed: () => _insertToken(h.name),
                      ),
                  ],
                ),
              ],
              if (widget.includeOperators && opChips.isNotEmpty) ...[
                const SizedBox(height: 10),
                const _ChipSectionTitle('OPERATORS & SYMBOLS'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final op in opChips)
                      ActionChip(
                        label: Text(
                          op,
                          style: mathMonoStyle.copyWith(fontSize: 12.5),
                        ),
                        onPressed: () => _insertToken(op),
                      ),
                  ],
                ),
              ],
              if (widget.includeRules &&
                  lv != null &&
                  lv.allowedRules.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const _ChipSectionTitle('UNLOCKED THEOREMS'),
                    const Spacer(),
                    Text(
                      '${visibleRules.length} shown',
                      style: const TextStyle(
                        fontSize: 11,
                        color: ScratchPalette.inkSubtle,
                      ),
                    ),
                  ],
                ),
                if (lv.allowedRules.length > 8) ...[
                  TextField(
                    controller: _ruleFilterCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Search unlocked theorems...',
                      prefixIcon: Icon(Icons.search_rounded, size: 16),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                ],
                if (visibleRules.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'No matching theorems.',
                      style: TextStyle(
                        fontSize: 12,
                        color: ScratchPalette.inkMuted,
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in visibleRules)
                        ActionChip(
                          backgroundColor:
                              ScratchPalette.brandInk.withValues(alpha: 0.08),
                          side: BorderSide(
                            color:
                                ScratchPalette.brandInk.withValues(alpha: 0.25),
                          ),
                          tooltip: rules[r]?.statement ?? r,
                          label: Text(
                            r,
                            style: mathMonoBoldStyle.copyWith(
                              fontSize: 12,
                              color: ScratchPalette.brandInk,
                            ),
                          ),
                          onPressed: () => _insertToken(r),
                        ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: validation.valid ? _submit : null,
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

class _ChipSectionTitle extends StatelessWidget {
  const _ChipSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: ScratchPalette.inkSubtle,
        ),
      ),
    );
  }
}
