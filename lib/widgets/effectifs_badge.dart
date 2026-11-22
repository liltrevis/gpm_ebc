import 'package:flutter/material.dart';

import '../core/effectifs.dart';

/// Compteur X/Y/Z place sur la même ligne que les boutons "Trier par" et
/// "Afficher" de l'onglet Effectifs.
class EffectifsBadge extends StatelessWidget {
  final EffectifsResume resume;

  const EffectifsBadge({super.key, required this.resume});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'X : Officiers - Y : Sous-officiers - Z : Militaires du rang',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'TOTAL ${resume.total}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                height: 1.1,
              ),
            ),
            Text(
              'X ${resume.x}   Y ${resume.y}   Z ${resume.z}',
              style: const TextStyle(fontSize: 10, height: 1.1),
            ),
          ],
        ),
      ),
    );
  }
}
