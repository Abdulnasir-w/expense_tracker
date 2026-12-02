import 'dart:io';

import 'package:flutter/material.dart';

class ReceiptRow extends StatelessWidget {
  const ReceiptRow({super.key, 
    required this.paths,
    required this.canAdd,
    required this.onAdd,
    required this.onOpen,
    required this.onRemove,
  });

  final List<String> paths;
  final bool canAdd;
  final VoidCallback onAdd;
  final ValueChanged<int> onOpen;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < paths.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 10, top: 6),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: () => onOpen(i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.file(
                        File(paths[i]),
                        width: 80,
                        height: 80,
                        fit: BoxFit.cover,
                        cacheWidth: 240,
                        errorBuilder: (_, __, ___) => Container(
                          width: 80,
                          height: 80,
                          color: cs.surfaceContainerHigh,
                          child: Icon(Icons.broken_image_outlined,
                              color: cs.onSurfaceVariant),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -6,
                    right: -6,
                    child: GestureDetector(
                      onTap: () => onRemove(i),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: cs.error,
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.surface, width: 2),
                        ),
                        child: Icon(Icons.close_rounded,
                            size: 14, color: cs.onError),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (canAdd)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Material(
                color: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                      color: cs.primary.withValues(alpha: 0.5), width: 1.4),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onAdd,
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo_rounded,
                            color: cs.primary, size: 24),
                        const SizedBox(height: 4),
                        Text(
                          paths.isEmpty ? 'Add' : 'Add more',
                          style: tt.labelSmall?.copyWith(
                              color: cs.primary, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}