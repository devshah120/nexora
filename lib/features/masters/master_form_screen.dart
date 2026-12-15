import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/states.dart';
import '../../shared/catalog.dart';
import '../../shared/forms/form_config.dart';
import '../../shared/forms/form_model.dart';
import '../../shared/forms/form_scaffold.dart';
import '../../shared/forms/lookups.dart';
import 'master_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// Creates, copies or edits any master with the website's own form.
/// Pops true when something was saved.
class MasterFormScreen extends ConsumerStatefulWidget {
  const MasterFormScreen({super.key, required this.type, this.id, this.copyFrom});
  final MasterType type;

  /// Edit this record; null = new.
  final String? id;

  /// Start a new record from this one.
  final String? copyFrom;

  @override
  ConsumerState<MasterFormScreen> createState() => _MasterFormScreenState();
}

class _MasterFormScreenState extends ConsumerState<MasterFormScreen> {
  FormModel? _model;
  Object? _loadError;

  ResourceForm get _form => widget.type.form!;
  bool get _editing => widget.id != null;

  @override
  void initState() {
    super.initState();
    if (widget.type.form != null) _load();
  }

  @override
  void dispose() {
    _model?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final source = widget.id ?? widget.copyFrom;
    try {
      final record = source == null ? null : Json.of(await ref.read(masterRepositoryProvider).get(widget.type.key, source));
      if (!mounted) return;
      if (!_editing && record != null) {
        // A copy gets its own photo.
        for (final f in _form.fields) {
          if (f.type == FieldType.image) record.remove(f.imageVersionField);
        }
      }
      final model = FormModel(sections: _form.sections, access: ref.read(accessProvider), editing: _editing, record: record, salarySplit: _form.salarySplit);
      setState(() => _model = model);
      if (source == null) await _prefill(model);
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  /// A brand-new record starts from the workspace's defaults and preselected
  /// choices. Neither is worth failing the form over.
  Future<void> _prefill(FormModel model) async {
    final section = _form.defaultsSection;
    if (section != null) {
      try {
        final s = await ref.read(apiClientProvider).getJson('/api/settings/$section');
        if (!mounted) return;
        for (final e in _form.defaultsMap.entries) {
          final v = s[e.value];
          if (v != null && v != '') model.prefill(e.key, v);
        }
      } catch (_) {}
    }
    for (final f in model.fields.where((f) => f.reference?.defaultLabel != null).toList()) {
      final cfg = f.reference!;
      try {
        final items = await ref.read(urlItemsProvider(cfg.url ?? '/api/masters/${cfg.resource}?pageSize=200&status=ACTIVE').future);
        final match = items.where((x) => recordLabel(x, cfg) == cfg.defaultLabel).firstOrNull;
        if (mounted && match != null && model.text(f.name).isEmpty) model.prefill(f.name, match.str('id'));
      } catch (_) {}
    }
  }

  Future<void> _save() async {
    final t = widget.type;
    final model = _model!;
    final repo = ref.read(masterRepositoryProvider);
    final values = model.payload();
    final res = _editing ? await repo.update(t.key, widget.id!, values) : await repo.create(t.key, values);
    if (!mounted) return;
    if (res.held) {
      // Not written yet, so there is nothing to attach a photo to.
      Toast.held(context, res.message);
    } else {
      final photoProblem = await _sendImages(widget.id ?? res.json.str('id'));
      if (!mounted) return;
      photoProblem == null ? Toast.success(context, '${t.label} ${_editing ? 'saved' : 'created'}') : Toast.show(context, photoProblem);
    }
    if (_editing) ref.invalidate(masterRecordProvider((t.key, widget.id!)));
    ref.invalidate(lookupRecordProvider);
    model.markSaved();
    context.pop(true);
  }

  /// Photos go up once the record exists. A failed upload doesn't undo it.
  Future<String?> _sendImages(String id) async {
    final api = ref.read(apiClientProvider);
    for (final f in _model!.fields) {
      if (f.type != FieldType.image || !_model!.images.containsKey(f.name)) continue;
      final path = f.imageUrl!.replaceFirst(':id', id);
      final image = _model!.images[f.name];
      try {
        image == null ? await api.delete(path) : await api.upload(path, bytes: image.bytes, filename: image.filename);
      } on ApiException catch (e) {
        return '${widget.type.label} saved, but the ${f.label.toLowerCase()} was not: ${e.displayMessage}';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.type;
    final title = _editing ? 'Edit ${t.label.toLowerCase()}' : 'New ${t.label.toLowerCase()}';
    final allowed = ref.watch(accessProvider).can(_editing ? t.editPermission : t.createPermission);
    if (t.form == null || !allowed) {
      return Scaffold(
        appBar: AppTopBar(title: Text(title)),
        body: const EmptyState(icon: AppIcons.lock, title: 'No access', message: 'Ask your administrator for the right to do this.'),
      );
    }
    if (_model == null) {
      return Scaffold(appBar: AppTopBar(title: Text(title)), body: _loadError == null ? const SkeletonList() : ErrorState(error: _loadError!, onRetry: _load));
    }
    return FormScaffold(title: title, submitLabel: _editing ? 'Save changes' : 'Create ${t.label.toLowerCase()}', model: _model!, recordId: widget.id, onSubmit: _save);
  }
}
