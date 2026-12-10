import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../faces.dart';
import '../room.dart';

/// One picture, large, with the others a tap away (ref_3's viewer).
class Lightbox extends StatefulWidget {
  const Lightbox({
    super.key,
    required this.items,
    required this.index,
    required this.cta,
    required this.onOpen,
  });
  final List<ExploreItem> items;
  final int index;
  final String cta;
  final void Function(ExploreItem) onOpen;

  @override
  State<Lightbox> createState() => _LightboxState();
}

class _LightboxState extends State<Lightbox> {
  late int _i = widget.index;

  void _step(int d) {
    final n = widget.items.length;
    setState(() => _i = (_i + d) % n < 0 ? n - 1 : (_i + d) % n);
    Haptics.tap();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.items[_i];
    return Scaffold(
      backgroundColor: Ptg.room,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Backdrop(title: it.title, image: it.image),
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onHorizontalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v < -200) _step(1);
                      if (v > 200) _step(-1);
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Padding(
                        key: ValueKey(it.id),
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        child: Hero(
                          tag: 'wall-${it.id}',
                          child: InteractiveViewer(
                            maxScale: 4,
                            child: ItemFace(item: it, face: Face.poster),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                  child: Column(
                    children: [
                      Text(
                        it.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: PtgText.display(
                          20,
                          weight: 700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        it.meta.toUpperCase(),
                        style: PtgText.body(
                          11,
                          weight: 800,
                          color: const Color(0xFFC9D2EC),
                        ).copyWith(letterSpacing: 1.3),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Previous',
                            onPressed: () => _step(-1),
                            icon: const Icon(Icons.arrow_back_rounded),
                            color: Colors.white,
                          ),
                          Expanded(
                            child: ChunkyButton(
                              label: widget.cta,
                              height: 44,
                              onPressed: () => widget.onOpen(it),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Next',
                            onPressed: () => _step(1),
                            icon: const Icon(Icons.arrow_forward_rounded),
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
