import 'package:flutter/material.dart';

import '../../core/network/api_exception.dart';
import '../../core/permissions/access.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/feedback.dart';
import 'form_config.dart';
import 'form_fields.dart';
import 'form_model.dart';

/// Thrown by a form's submit when the user backed out of its last question:
/// the form stays open as it was.
class FormCancelled implements Exception {
  const FormCancelled();
}

/// A short form in a bottom sheet. [onSubmit] gets the payload, and what it
/// returns is what the sheet returns. A refusal from the server is shown in
/// the sheet, beside the field it is about.
Future<T?> showFormSheet<T>(
  BuildContext context, {
  required String title,
  required String submitLabel,
  required List<FieldConfig> fields,
  required Future<T> Function(Json values) onSubmit,
  Json? record,
  String? message,
  bool destructive = false,
}) {
  // Sheets declare exactly the fields to show, so none is gated here.
  final model = FormModel(sections: [SectionConfig('', fields)], access: const Access(permissions: {'*'}, products: {'ERP', 'HRMS'}), record: record);
  return showAppSheet<T>(
    context,
    builder: (_) => _FormSheet<T>(title: title, message: message, submitLabel: submitLabel, model: model, onSubmit: onSubmit, destructive: destructive),
  );
}

class _FormSheet<T> extends StatefulWidget {
  const _FormSheet({required this.title, required this.submitLabel, required this.model, required this.onSubmit, required this.destructive, this.message});
  final String title;
  final String? message;
  final String submitLabel;
  final FormModel model;
  final bool destructive;
  final Future<T> Function(Json values) onSubmit;

  @override
  State<_FormSheet<T>> createState() => _FormSheetState<T>();
}

class _FormSheetState<T> extends State<_FormSheet<T>> {
  final _sections = GlobalKey<FormSectionsState>();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    widget.model.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final problems = widget.model.validate();
    widget.model.showErrors(problems);
    setState(() => _error = null);
    if (problems.isNotEmpty) {
      _sections.currentState?.revealFirstError();
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await widget.onSubmit(widget.model.payload());
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (e) {
      if (!mounted) return;
      widget.model.showErrors(e.fieldErrors);
      setState(() => _error = e.displayMessage);
    } on FormCancelled {
      return;
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.title, style: AppText.title),
        if (widget.message != null) ...[const SizedBox(height: AppSpace.sm), Text(widget.message!, style: AppText.secondary)],
        const SizedBox(height: AppSpace.lg),
        FormSections(key: _sections, model: widget.model, cards: false),
        if (_error != null) ...[const SizedBox(height: AppSpace.md), Text(_error!, style: AppText.secondary.copyWith(color: AppColors.danger))],
        const SizedBox(height: AppSpace.lg),
        widget.destructive
            ? AppButton.danger(label: widget.submitLabel, expand: true, loading: _busy, onPressed: _submit)
            : AppButton(label: widget.submitLabel, expand: true, loading: _busy, onPressed: _submit),
      ]),
    );
  }
}
