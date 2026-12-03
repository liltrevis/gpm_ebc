import 'package:flutter/material.dart';

import '../services/identifiants_service.dart';

/// Volet « Sécurité » de l'application : connexion, biométrie, mémorisation
/// des identifiants. Tous les réglages sont personnalisés par l'utilisateur.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final _identifiantsService = IdentifiantsService();

  final _identifiant = TextEditingController();
  final _motDePasse = TextEditingController();

  bool _memoriser = false;
  bool _biometrie = false;
  bool _chargement = true;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final memorises = await _identifiantsService.charger();
    if (!mounted) return;
    setState(() {
      _memoriser = memorises != null;
      _identifiant.text = memorises?.identifiant ?? '';
      _motDePasse.text = memorises?.motDePasse ?? '';
      _biometrie = memorises?.biometrie ?? false;
      _chargement = false;
    });
  }

  Future<void> _basculerMemorisation(bool valeur) async {
    setState(() => _memoriser = valeur);
    if (valeur) {
      // La mémorisation doit être activeée : aucun identifiant connu à stocker
      // pour le moment, l'utilisateur retiendra ses identifiants à la
      // prochaine connexion.
      await _identifiantsService.definirMemoire(true);
    } else {
      await _identifiantsService.desactiverMemoire();
    }
    await _charger();
  }

  Future<void> _basculerBiometrie(bool valeur) async {
    setState(() => _biometrie = valeur);
    await _identifiantsService.definirBiometrie(valeur);
  }

  @override
  void dispose() {
    _identifiant.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sécurité'),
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
                    const Icon(Icons.lock_outline),
                    const SizedBox(width: 8),
                    Text('Securite de la connexion',
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 8),
                if (_chargement)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Se souvenir de mes identifiants',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Switch(
                        value: _memoriser,
                        onChanged: _basculerMemorisation,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Reconnaissance par empreinte / visage',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Switch(
                        value: _biometrie,
                        onChanged: _basculerBiometrie,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Les identifiants sont stockes de maniere securisee '
                  '(stockage securise du systeme ou fichier local sur Windows). '
                  'La reconnaissance biometricque n\'est pas disponible sur Windows.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Aide'),
            subtitle: const Text(
              'La securite de l\'application repose sur l\'authentification '
              'locale et la reconnaissance biométrique de l\'appareil.'),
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
