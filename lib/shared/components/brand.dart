import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The NEXORA mark: the web logo's slanted N, drawn on
/// transparency for white surfaces (same artwork as the launcher icon;
/// regenerate with tool/make_icon.py). The web favicon itself is kept at
/// assets/brand/nexora_logo.png.
class NexoraMark extends StatelessWidget {
  const NexoraMark({super.key, this.size = 40});
  final double size;

  static const asset = 'assets/brand/nexora_mark.png';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'NEXORA',
      image: true,
      child: Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        // Decode at the displayed size, not the 512px source.
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      ),
    );
  }
}

class NexoraWordmark extends StatelessWidget {
  const NexoraWordmark({super.key, this.size = 40, this.showTagline = false});
  final double size;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      NexoraMark(size: size),
      SizedBox(width: size * 0.3),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('NEXORA', style: AppText.title.copyWith(fontSize: size * 0.5, letterSpacing: 1.2, fontWeight: FontWeight.w700, height: 1.1)),
        if (showTagline) Text('by BondByte', style: AppText.caption.copyWith(fontSize: size * 0.27)),
      ]),
    ]);
  }
}
