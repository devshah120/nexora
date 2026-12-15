import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/feedback.dart';
import '../masters/master_repository.dart';
import '../../core/theme/app_icons.dart';

class ScanHit {
  const ScanHit(this.item, this.variant);
  final Json item;
  final Json? variant;
}

/// Resolves a scanned code to a product the way the web POS does: item code
/// via the server's search first, then an exact variant SKU / barcode match
/// across the catalogue.
final scanLookupProvider = Provider((ref) {
  final repo = ref.watch(masterRepositoryProvider);
  return (String code) async {
    final needle = code.trim().toLowerCase();
    ScanHit? match(Json it) {
      if (it.str('itemCode').toLowerCase() == needle) return ScanHit(it, null);
      for (final v in it.list('variants')) {
        if (v.str('sku').toLowerCase() == needle || v.str('barcode').toLowerCase() == needle) return ScanHit(it, v);
      }
      return null;
    }

    final quick = await repo.list('items', query: code.trim(), pageSize: 20);
    for (final it in quick.items) {
      if (match(it) case final hit?) return hit;
    }
    // Variant barcodes aren't in the server's search fields; scan the
    // catalogue (capped, so a huge catalogue can't stall the phone).
    for (var page = 1; page <= 10; page++) {
      final p = await repo.list('items', page: page, pageSize: 200);
      for (final it in p.items) {
        if (match(it) case final hit?) return hit;
      }
      if (!p.hasMore) break;
    }
    return null;
  };
});

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _busy = false;
  String? _last;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _lookup(String code) async {
    if (_busy || code.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _last = code;
    });
    unawaited(HapticFeedback.mediumImpact());
    try {
      final hit = await ref.read(scanLookupProvider)(code);
      if (!mounted) return;
      if (hit == null) {
        Toast.show(context, 'No product matches “$code”.');
      } else {
        await _controller.stop();
        if (!mounted) return;
        await showAppSheet<void>(context, builder: (_) => _HitSheet(hit: hit));
        if (mounted) await _controller.start();
      }
    } catch (e) {
      if (mounted) Toast.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manual() async {
    final c = TextEditingController();
    final code = await showAppSheet<String>(
      context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('Enter code', style: AppText.title),
          const SizedBox(height: AppSpace.lg),
          AppTextField(controller: c, autofocus: true, hint: 'Item code, SKU or barcode', onSubmitted: (v) => Navigator.pop(ctx, v)),
          const SizedBox(height: AppSpace.lg),
          AppButton(label: 'Look up', expand: true, onPressed: () => Navigator.pop(ctx, c.text)),
        ]),
      ),
    );
    c.dispose();
    if (code != null) await _lookup(code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Scan barcode', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(tooltip: 'Torch', color: Colors.white, icon: const Icon(AppIcons.flashlight), onPressed: () => _controller.toggleTorch()),
          IconButton(tooltip: 'Switch camera', color: Colors.white, icon: const Icon(AppIcons.cameraSwitch), onPressed: () => _controller.switchCamera()),
        ],
      ),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final v = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
            if (v != null) _lookup(v);
          },
        ),
        // Dimmed surround with a clear window and corner brackets.
        const Positioned.fill(child: IgnorePointer(child: _Viewfinder())),
        Positioned(
          left: AppSpace.gutter,
          right: AppSpace.gutter,
          bottom: AppSpace.xl + MediaQuery.paddingOf(context).bottom,
          child: Column(children: [
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
                decoration: BoxDecoration(color: AppColors.navy.withValues(alpha: 0.78), borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.navyLine)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (_busy)
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onNavy))
                  else
                    const Icon(AppIcons.scan, size: 16, color: AppColors.onNavy),
                  const SizedBox(width: AppSpace.sm),
                  Flexible(child: Text(_busy ? 'Looking up ${_last ?? ''}…' : 'Point at a product barcode', style: AppText.label.copyWith(color: AppColors.onNavy), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            AppButton.secondary(label: 'Enter code manually', icon: AppIcons.keyboard, onPressed: _manual),
          ]),
        ),
      ]),
    );
  }
}

class _Viewfinder extends StatefulWidget {
  const _Viewfinder();

  @override
  State<_Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<_Viewfinder> with SingleTickerProviderStateMixin {
  late final _line = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _line.stop();
    } else if (!_line.isAnimating) {
      _line.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return AnimatedBuilder(
      animation: _line,
      builder: (_, _) => CustomPaint(painter: _ViewfinderPainter(line: reduced ? null : Curves.easeInOut.transform(_line.value))),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  _ViewfinderPainter({this.line});
  final double? line;

  @override
  void paint(Canvas canvas, Size size) {
    final w = (size.width - 2 * AppSpace.xxl).clamp(220.0, 300.0);
    const h = 180.0;
    final window = Rect.fromCenter(center: size.center(const Offset(0, -24)), width: w, height: h);
    final rr = RRect.fromRectAndRadius(window, const Radius.circular(AppRadius.lg));
    // Scrim with a hole.
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(rr)),
      Paint()..color = AppColors.navy.withValues(alpha: 0.55),
    );
    // Corner brackets.
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const arm = 26.0;
    const r = AppRadius.lg;
    for (final (cx, cy, sx, sy) in [(window.left, window.top, 1.0, 1.0), (window.right, window.top, -1.0, 1.0), (window.left, window.bottom, 1.0, -1.0), (window.right, window.bottom, -1.0, -1.0)]) {
      final path = Path()
        ..moveTo(cx, cy + sy * arm)
        ..lineTo(cx, cy + sy * r)
        ..arcToPoint(Offset(cx + sx * r, cy), radius: const Radius.circular(r), clockwise: sx * sy > 0)
        ..lineTo(cx + sx * arm, cy);
      canvas.drawPath(path, p);
    }
    // Scan line.
    if (line != null) {
      final y = window.top + 14 + (window.height - 28) * line!;
      final rect = Rect.fromLTWH(window.left + 16, y - 1, window.width - 32, 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1)),
        Paint()
          ..shader = LinearGradient(colors: [AppColors.primarySoft.withValues(alpha: 0), AppColors.primarySoft, AppColors.primarySoft.withValues(alpha: 0)]).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) => old.line != line;
}

class _HitSheet extends StatelessWidget {
  const _HitSheet({required this.hit});
  final ScanHit hit;

  @override
  Widget build(BuildContext context) {
    final it = hit.item;
    final v = hit.variant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const IconTile(AppIcons.package, size: 44),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it.str('name'), style: AppText.title),
              Text([it.str('itemCode'), if (v != null) v.str('sku')].join(' · '), style: AppText.secondary),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.lg),
        if (v != null) KeyValueRow('Variant', [v.str('size'), v.str('color')].where((s) => s.isNotEmpty).join(' / ')),
        KeyValueRow('Selling price', Money.format(it.money('sellingPrice'))),
        KeyValueRow('GST', '${formatQty(it.number('taxRatePercent'))}%'),
        if (it.str('hsnCode').isNotEmpty) KeyValueRow('HSN', it.str('hsnCode')),
        const SizedBox(height: AppSpace.lg),
        AppButton(
          label: 'Open product',
          expand: true,
          onPressed: () {
            Navigator.pop(context);
            context.push('/masters/items/${it.str('id')}');
          },
        ),
        const SizedBox(height: AppSpace.sm),
        AppButton.ghost(
          label: 'Check stock',
          expand: true,
          onPressed: () {
            Navigator.pop(context);
            context.push(Uri(path: '/reports/stock-summary', queryParameters: {'itemName': it.str('name')}).toString());
          },
        ),
      ]),
    );
  }
}
