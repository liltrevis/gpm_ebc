import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/rappel_delai.dart';

/// Section « Notifications » du tableau de bord : UN seul bloc de rappels de
/// délais. Chaque ligne indique si le rappel a déjà été exploité et permet
/// d'ouvrir directement l'enregistrement concerné.
class NotificationsPanel extends StatelessWidget {
  const NotificationsPanel({
    super.key,
    required this.reminders,
    required this.exploites,
    this.onTap,
    this.onToutExploiter,
    this.chargement = false,
  });

  final List<RappelDelai> reminders;
  final Set<String> exploites;
  final ValueChanged<RappelDelai>? onTap;
  final VoidCallback? onToutExploiter;
  final bool chargement;

  int get _nonExploites =>
      reminders.where((r) => !exploites.contains(r.id)).length;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.notifications, color: AppTheme.slate, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Notifications',
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                if (_nonExploites > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_nonExploites non exploité${_nonExploites > 1 ? 's' : ''}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppTheme.red,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
              ],
            ),
            if (_nonExploites > 0 && onToutExploiter != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onToutExploiter,
                  icon: const Icon(Icons.done_all, size: 16),
                  label: const Text('Tout marquer exploité'),
                ),
              ),
            if (chargement && reminders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            const SizedBox(height: 6),
            if (reminders.isEmpty && !chargement)
              Text(
                'Aucun rappel de délai.',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              for (final rappel in reminders) _ligne(context, rappel),
          ],
        ),
      ),
    );
  }

  Widget _ligne(BuildContext context, RappelDelai rappel) {
    final exploite = exploites.contains(rappel.id);
    final depasse = rappel.estDepassee();
    final couleur = depasse
        ? AppTheme.red
        : (rappel.joursRestants() <= 3 ? AppTheme.amber : AppTheme.slate);
    final icone = switch (rappel.origine) {
      OrigineRappel.position => Icons.place_outlined,
      OrigineRappel.service => Icons.event_note_outlined,
      OrigineRappel.parcours => Icons.assignment_ind_outlined,
    };

    return InkWell(
      onTap: onTap == null ? null : () => onTap!(rappel),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: exploite
              ? null
              : Border(
                  left: BorderSide(color: couleur, width: 3),
                ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, size: 18, color: couleur),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          rappel.titre,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                fontWeight: exploite
                                    ? FontWeight.normal
                                    : FontWeight.w600,
                              ),
                        ),
                      ),
                      if (onTap != null)
                        const Icon(Icons.arrow_forward_ios,
                            size: 12, color: AppTheme.slate),
                    ],
                  ),
                  if (rappel.message != null)
                    Text(
                      rappel.message!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        [
                          rappel.rubrique,
                          rappel.echeanceTexte,
                          rappel.libelleDelai(),
                        ].join(' · '),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: couleur),
                      ),
                      _etat(exploite),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _etat(bool exploite) {
    final couleur = exploite ? AppTheme.green : AppTheme.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            exploite ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 11,
            color: couleur,
          ),
          const SizedBox(width: 3),
          Text(
            exploite ? 'Exploité' : 'Non exploité',
            style: TextStyle(
              fontSize: 10,
              color: couleur,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
