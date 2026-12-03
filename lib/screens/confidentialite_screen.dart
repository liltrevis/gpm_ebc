import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../providers/preferences_provider.dart';

/// Volet « Confidentialité » de l'application : personnalisation de
/// l'affichage des données sensibles de la base.
class ConfidentialiteScreen extends StatefulWidget {
  const ConfidentialiteScreen({super.key});

  @override
  State<ConfidentialiteScreen> createState() => _ConfidentialiteScreenState();
}

class _ConfidentialiteScreenState extends State<ConfidentialiteScreen> {
  @override
  Widget build(BuildContext context) {
    final preferences = context.watch<PreferencesProvider>();
    final masquage = preferences.masquageDonneesConfidentielles;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Confidentialité'),
        automaticallyImplyLeading: true,
        leading: BackButton(onPressed: () => Navigator.maybePop(context)),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Retour'),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.visibility_off_outlined),
                    const SizedBox(width: 8),
                    Text('Donnees sensibles',
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Masquer les informations sensibles dans l\'affichage',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    Switch(
                      value: masquage,
                      onChanged: (v) =>
                          context.read<PreferencesProvider>().sauvegarderMasquage(v),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Les donnees sensibles (N° CIM, CNI, NNI, Passeport, MUGFCI, '
                  'FPM, CMU) sont masquees par exemple par « *** » dans l\'affichage '
                  'du personnel lorsque cet option est activee.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Champs masques',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: DonneesSensibles.libelles
                      .map((libelle) => Chip(
                            label: Text(libelle),
                            avatar: const Icon(Icons.lock_outline, size: 14),
                          ))
                      .toList(),
                ),
              ],
            ),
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
