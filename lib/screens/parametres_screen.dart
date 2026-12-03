import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/configuration_rappel.dart';
import '../providers/notifications_provider.dart';
import '../providers/preferences_provider.dart';

/// Volet « Paramètres » de l'application : personnalisation de l'interface.
class ParametresScreen extends StatefulWidget {
  const ParametresScreen({super.key});

  @override
  State<ParametresScreen> createState() => _ParametresScreenState();
}

class _ParametresScreenState extends State<ParametresScreen> {
  late final TextEditingController _joursAvant;

  @override
  void initState() {
    super.initState();
    _joursAvant = TextEditingController(
      text: '${context.read<PreferencesProvider>().joursAvantRappel}',
    );
  }

  @override
  void dispose() {
    _joursAvant.dispose();
    super.dispose();
  }

  Future<void> _sauvegarderMode(ModeRappel mode) async {
    await context.read<PreferencesProvider>().sauvegarderRappel(mode: mode);
    await context.read<NotificationsProvider>().rafraichir();
    if (mounted) setState(() {});
  }

  Future<void> _sauvegarderJoursAvant() async {
    final valeur = int.tryParse(_joursAvant.text.trim());
    if (valeur == null || valeur < 0) return;
    final jours = valeur > 365 ? 365 : valeur;
    _joursAvant.text = '$jours';
    await context.read<PreferencesProvider>().sauvegarderRappel(
          joursAvant: jours,
        );
    await context.read<NotificationsProvider>().rafraichir();
  }

  Future<void> _reinitialiser() async {
    await context.read<PreferencesProvider>().reinitialiser();
    _joursAvant.text =
        '${context.read<PreferencesProvider>().joursAvantRappel}';
    await context.read<NotificationsProvider>().rafraichir();
  }

  @override
  Widget build(BuildContext context) {
    final preferences = context.watch<PreferencesProvider>();
    final themeMode = preferences.themeMode;
    final modeRappel = preferences.modeRappel;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paramètres'),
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
                    const Icon(Icons.settings_outlined),
                    const SizedBox(width: 8),
                    Text('Theme',
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 8),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.light,
                  groupValue: themeMode,
                  onChanged: (v) =>
                      context.read<PreferencesProvider>().sauvegarderTheme(v!),
                  title: const Text('Clair'),
                  secondary: Icon(Icons.light_mode),
                ),
                RadioListTile<ThemeMode>(
                  value: ThemeMode.dark,
                  groupValue: themeMode,
                  onChanged: (v) =>
                      context.read<PreferencesProvider>().sauvegarderTheme(v!),
                  title: const Text('Sombre'),
                  secondary: Icon(Icons.dark_mode),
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
                Row(
                  children: [
                    const Icon(Icons.notifications_active_outlined),
                    const SizedBox(width: 8),
                    Text('Rappels de délais',
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Valable pour toutes les rubriques avec une durée renseignée '
                  '(permission, mission, service, parcours...).',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                RadioListTile<ModeRappel>(
                  value: ModeRappel.chaqueJour,
                  groupValue: modeRappel,
                  onChanged: (v) => _sauvegarderMode(v ?? ModeRappel.chaqueJour),
                  title: const Text('Chaque jour'),
                  subtitle: const Text("Rappel quotidien jusqu'à l'échéance"),
                ),
                RadioListTile<ModeRappel>(
                  value: ModeRappel.joursAvant,
                  groupValue: modeRappel,
                  onChanged: (v) => _sauvegarderMode(v ?? ModeRappel.joursAvant),
                  title: const Text('À partir de (nombre de jours avant)'),
                  subtitle: const Text('Le rappel apparaît N jours avant l’échéance'),
                ),
                if (modeRappel == ModeRappel.joursAvant)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: TextField(
                            controller: _joursAvant,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            decoration: const InputDecoration(
                              labelText: 'Jours',
                              isDense: true,
                            ),
                            onSubmitted: (_) => _sauvegarderJoursAvant(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text('jours avant l’échéance'),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _sauvegarderJoursAvant,
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('Appliquer'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.restart_alt),
            title: const Text('Restaurer les parametres par defaut'),
            subtitle: const Text(
              'Remet le theme, la confidentialite et les rappels a leur valeur initiale.',
            ),
            onTap: _reinitialiser,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('A propos'),
            subtitle: const Text('GPM-2EBC - version 1.0'),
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
