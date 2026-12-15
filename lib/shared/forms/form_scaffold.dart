import 'package:flutter/material.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/cards.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/feedback.dart';
import 'form_fields.dart';
import 'form_model.dart';
import 'form_sheet.dart';
import '../../core/widgets/bars.dart';

/// Actions pinned to the bottom of a screen.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ActionBar(
    child: Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: children[i])],
      ],
    ),
  );
}

/// Asks before throwing away what was typed.
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({super.key, required this.isDirty, required this.child});
  final bool Function() isDirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      final nav = Navigator.of(context);
      if (!isDirty() || await confirmSheet(context, title: 'Leave without saving?', message: 'What you changed here will be lost.', confirmLabel: 'Leave', destructive: true)) nav.pop(result);
    },
    child: child,
  );
}

/// A full-screen form: checks what it can, runs [onSubmit] (which pops the
/// screen when it succeeds) and shows a refusal beside the fields it is about.
class FormScaffold extends StatefulWidget {
  const FormScaffold({super.key, required this.title, required this.submitLabel, required this.model, required this.onSubmit, this.recordId, this.header, this.footer, this.readOnly = false});
  final String title;
  final String submitLabel;
  final FormModel model;
  final String? recordId;
  final Future<void> Function() onSubmit;
  final Widget? header;
  final Widget? footer;

  /// Shows the values without a save button (view right only).
  final bool readOnly;

  @override
  State<FormScaffold> createState() => _FormScaffoldState();
}

class _FormScaffoldState extends State<FormScaffold> {
  final _sections = GlobalKey<FormSectionsState>();
  final _scroll = ScrollController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final problems = widget.model.validate();
    widget.model.showErrors(problems);
    setState(() => _error = null);
    if (problems.isNotEmpty) {
      Toast.show(context, problems.length == 1 ? 'One field needs attention' : '${problems.length} fields need attention');
      _sections.currentState?.revealFirstError();
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.onSubmit();
    } on ApiException catch (e) {
      if (!mounted) return;
      widget.model.showErrors(e.fieldErrors);
      setState(() => _error = e.displayMessage);
      Toast.error(context, e);
      final onScreen = widget.model.fields.any((f) => e.fieldErrors.keys.any((k) => k == f.name || k.startsWith('${f.name}.')));
      onScreen ? _sections.currentState?.revealFirstError() : _scroll.jumpTo(0);
    } on FormCancelled {
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedGuard(
      isDirty: () => widget.model.dirty && !widget.readOnly,
      child: Scaffold(
        appBar: AppTopBar(title: Text(widget.title)),
        body: SingleChildScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, AppSpace.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.header != null) ...[widget.header!, const SizedBox(height: AppSpace.md)],
              if (_error != null) ...[
                Semantics(
                  liveRegion: true,
                  child: InfoBanner(title: 'Not saved', message: _error!, icon: AppIcons.error, color: AppColors.danger, background: AppColors.dangerBg, line: AppColors.dangerLine),
                ),
                const SizedBox(height: AppSpace.md),
              ],
              IgnorePointer(
                ignoring: widget.readOnly || _busy,
                child: FormSections(key: _sections, model: widget.model, recordId: widget.recordId),
              ),
              if (widget.footer != null) ...[const SizedBox(height: AppSpace.md), widget.footer!],
            ],
          ),
        ),
        bottomNavigationBar: widget.readOnly
            ? null
            : BottomActions(
                children: [AppButton(label: widget.submitLabel, expand: true, loading: _busy, onPressed: _submit)],
              ),
      ),
    );
  }
}
