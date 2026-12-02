import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/rbac.dart';
import '../models/dossier_suivi.dart';
import '../models/personnel.dart';
import '../providers/auth_provider.dart';
import '../providers/dossier_suivi_provider.dart';

/// Sections du dossier de suivi integrees directement dans la fiche d'un
/// militaire : parcours (missions/stages/qualifications), punitions, dossier
/// medical, notations mensuelles (/20) et historique personnel.
class DossierSuiviSections extends StatefulWidget {
  final Personnel personnel;
  const DossierSuiviSections({super.key, required this.personnel});

  @override
  State<DossierSuiviSections> createState() => _DossierSuiviSectionsState();
}

class _DossierSuiviSectionsState extends State<DossierSuiviSections> {
  int get _militaireId => widget.personnel.id!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<DossierSuiviProvider>().charger(_militaireId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.peut(Perm.dossierRead)) return const SizedBox.shrink();

    final provider = context.watch<DossierSuiviProvider>();
    final pret = provider.militaireId == _militaireId && !provider.loading;
    if (!pret) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final peutModifier = auth.peut(Perm.dossierUpdate);
    final peutMedical = auth.peut(Perm.dossierMedical);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionParcours(provider, peutModifier),
        _sectionPunitions(provider, peutModifier),
        if (peutMedical)
          _sectionMedical(provider, peutModifier)
        else
          _sectionMedicalRefuse(),
        _sectionNotations(provider, peutModifier),
        _sectionDotation(provider, peutModifier),
        _sectionHistorique(provider),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Parcours
  // ---------------------------------------------------------------------------
  Widget _sectionParcours(
      DossierSuiviProvider provider, bool peutModifier) {
    return _carte(
      titre: 'Missions, stages et parcours',
      icone: Icons.route,
      peutAjouter: peutModifier,
      onAjouter: _formParcours,
      vide: 'Aucune mission, stage, qualification ou activité enregistrée.',
      enfants: [
        for (final e in provider.parcours) _entreeParcours(e, provider, peutModifier),
      ],
    );
  }

  Widget _entreeParcours(
    DossierParcours e,
    DossierSuiviProvider provider,
    bool peutModifier,
  ) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CircleAvatar(
        radius: 16,
        child: Icon(_iconeParcours(e.type), size: 18),
      ),
      title: Text(e.libelle),
      subtitle: _sousTitre([
        _ligneDate('Date', e.date),
        kTypesParcours[e.type] ?? '',
        if ((e.certificat ?? '').trim().isNotEmpty)
          'Certificat : ${e.certificat}',
        if ((e.lieu ?? '').trim().isNotEmpty) 'Lieu : ${e.lieu}',
        if ((e.duree ?? '').trim().isNotEmpty) 'Durée : ${e.duree}',
        if ((e.observation ?? '').trim().isNotEmpty) e.observation!,
      ]),
      isThreeLine: true,
      trailing: peutModifier
          ? _menu(
              onEditer: () => _formParcours(e),
              onSupprimer: () => _supprimer(
                'Supprimer cette entrée du parcours ?',
                () => provider.supprimerParcours(
                  e.id!,
                  utilisateurId: _utilisateurId,
                  utilisateurNom: _utilisateurNom,
                ),
              ),
            )
          : null,
      onTap: peutModifier ? () => _formParcours(e) : null,
    );
  }

  // ---------------------------------------------------------------------------
  // Punitions
  // ---------------------------------------------------------------------------
  Widget _sectionPunitions(
      DossierSuiviProvider provider, bool peutModifier) {
    return _carte(
      titre: 'Punitions',
      icone: Icons.gavel,
      peutAjouter: peutModifier,
      onAjouter: _formPunition,
      vide: 'Aucune punition enregistrée.',
      enfants: [
        for (final e in provider.punitions)
          _entreePunition(e, provider, peutModifier),
      ],
    );
  }

  Widget _entreePunition(
    DossierPunition e,
    DossierSuiviProvider provider,
    bool peutModifier,
  ) {
    final titre = (e.motif ?? '').trim().isEmpty ? 'Punition' : e.motif!;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: Theme.of(context).colorScheme.errorContainer,
        child: Icon(Icons.gavel,
            size: 18, color: Theme.of(context).colorScheme.onErrorContainer),
      ),
      title: Text(titre),
      subtitle: _sousTitre([
        _ligneDate('Date', e.date),
        if ((e.sanction ?? '').trim().isNotEmpty)
          'Sanction : ${e.sanction}',
        if ((e.duree ?? '').trim().isNotEmpty) 'Durée : ${e.duree}',
        if ((e.autorite ?? '').trim().isNotEmpty)
          'Autorité : ${e.autorite}',
        if ((e.reference ?? '').trim().isNotEmpty)
          'Référence : ${e.reference}',
        if ((e.observation ?? '').trim().isNotEmpty) e.observation!,
      ]),
      isThreeLine: true,
      trailing: peutModifier
          ? _menu(
              onEditer: () => _formPunition(e),
              onSupprimer: () => _supprimer(
                'Supprimer cette punition ?',
                () => provider.supprimerPunition(
                  e.id!,
                  utilisateurId: _utilisateurId,
                  utilisateurNom: _utilisateurNom,
                ),
              ),
            )
          : null,
      onTap: peutModifier ? () => _formPunition(e) : null,
    );
  }

  // ---------------------------------------------------------------------------
  // Medical
  // ---------------------------------------------------------------------------
  Widget _sectionMedical(DossierSuiviProvider provider, bool peutModifier) {
    return _carte(
      titre: 'Dossier médical',
      icone: Icons.local_hospital,
      peutAjouter: peutModifier,
      onAjouter: _formMedical,
      vide: 'Aucune entrée au dossier médical.',
      enfants: [
        for (final e in provider.medical)
          _entreeMedical(e, provider, peutModifier),
      ],
    );
  }

  Widget _entreeMedical(
    DossierMedical e,
    DossierSuiviProvider provider,
    bool peutModifier,
  ) {
    final titre =
        (e.maladie ?? '').trim().isEmpty ? 'Consultation' : e.maladie!;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: Theme.of(context).colorScheme.tertiaryContainer,
        child: Icon(Icons.local_hospital,
            size: 18,
            color: Theme.of(context).colorScheme.onTertiaryContainer),
      ),
      title: Text(titre),
      subtitle: _sousTitre([
        _ligneDate('Date', e.date),
        if ((e.aptitude ?? '').trim().isNotEmpty)
          'Aptitude : ${e.aptitude}',
        if ((e.traitement ?? '').trim().isNotEmpty)
          'Traitement : ${e.traitement}',
        if ((e.medecin ?? '').trim().isNotEmpty) 'Médecin : ${e.medecin}',
        if ((e.infos ?? '').trim().isNotEmpty) e.infos!,
      ]),
      isThreeLine: true,
      trailing: peutModifier
          ? _menu(
              onEditer: () => _formMedical(e),
              onSupprimer: () => _supprimer(
                'Supprimer cette entrée médicale ?',
                () => provider.supprimerMedical(
                  e.id!,
                  utilisateurId: _utilisateurId,
                  utilisateurNom: _utilisateurNom,
                ),
              ),
            )
          : null,
      onTap: peutModifier ? () => _formMedical(e) : null,
    );
  }

  Widget _sectionMedicalRefuse() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.lock_outline),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Le dossier médical est réservé au Commandant et au chef de peloton.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Notations mensuelles
  // ---------------------------------------------------------------------------
  Widget _sectionNotations(
      DossierSuiviProvider provider, bool peutModifier) {
    final derniere = provider.derniereNotation;
    return _carte(
      titre: 'Notations et manière de servir',
      icone: Icons.star,
      peutAjouter: peutModifier,
      onAjouter: _formNotation,
      vide: 'Aucune notation mensuelle.',
      enfants: [
        if (derniere != null &&
            ((derniere.forces ?? '').trim().isNotEmpty ||
                (derniere.faiblesses ?? '').trim().isNotEmpty ||
                (derniere.appreciation ?? '').trim().isNotEmpty))
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Manière habituelle de servir',
                    style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                if ((derniere.forces ?? '').trim().isNotEmpty)
                  _appreciation('Forces', derniere.forces!),
                if ((derniere.faiblesses ?? '').trim().isNotEmpty)
                  _appreciation('Faiblesses', derniere.faiblesses!),
                if ((derniere.appreciation ?? '').trim().isNotEmpty)
                  _appreciation('Appréciation', derniere.appreciation!),
              ],
            ),
          ),
        for (final e in provider.notations)
          _entreeNotation(e, provider, peutModifier),
      ],
    );
  }

  Widget _entreeNotation(
    DossierNotation e,
    DossierSuiviProvider provider,
    bool peutModifier,
  ) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Icon(Icons.star,
            size: 18,
            color: Theme.of(context).colorScheme.onPrimaryContainer),
      ),
      title: Text(libellePeriode(e.periode)),
      subtitle: _sousTitre([
        if (e.note != null) 'Note : ${noteSur20(e.note)}',
        if ((e.appreciation ?? '').trim().isNotEmpty) e.appreciation!,
        if ((e.evaluateur ?? '').trim().isNotEmpty)
          'Évaluateur : ${e.evaluateur}',
        _ligneDate('Date', e.date),
      ]),
      isThreeLine: true,
      trailing: peutModifier
          ? _menu(
              onEditer: () => _formNotation(e),
              onSupprimer: () => _supprimer(
                'Supprimer cette notation ?',
                () => provider.supprimerNotation(
                  e.id!,
                  utilisateurId: _utilisateurId,
                  utilisateurNom: _utilisateurNom,
                ),
              ),
            )
          : null,
      onTap: peutModifier ? () => _formNotation(e) : null,
    );
  }

  Widget _appreciation(String libelle, String valeur) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text.rich(TextSpan(children: [
        TextSpan(
            text: '$libelle : ',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        TextSpan(text: valeur),
      ])),
    );
  }

  // ---------------------------------------------------------------------------
  // Dotation (arme individuelle et tenues)
  // ---------------------------------------------------------------------------
  Widget _sectionDotation(
      DossierSuiviProvider provider, bool peutModifier) {
    final dotation = provider.dotation;
    final tenues = dotation?.tenues ?? const <String>[];
    final arme = (dotation?.armeIndividuelle ?? '').trim();
    return _carte(
      titre: 'Dotation',
      icone: Icons.inventory_2_outlined,
      peutAjouter: peutModifier,
      libelleAjouter: dotation == null ? 'Ajouter' : 'Modifier',
      onAjouter: _formDotation,
      vide: 'Aucune dotation renseignée.',
      enfants: dotation == null
          ? const []
          : [
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: CircleAvatar(
                  radius: 16,
                  child: Icon(Icons.shield_outlined, size: 18),
                ),
                title: const Text('Arme individuelle'),
                subtitle:
                    Text(arme.isEmpty ? 'Numéro non renseigné' : arme),
                trailing: peutModifier
                    ? const Icon(Icons.edit, size: 18)
                    : null,
                onTap: peutModifier ? _formDotation : null,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tenues possédées',
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 6),
                    if (tenues.isEmpty)
                      Text('Aucune tenue enregistrée.',
                          style: Theme.of(context).textTheme.bodySmall)
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final tenue in tenues)
                            Chip(
                              avatar: const Icon(Icons.checkroom, size: 16),
                              label: Text(tenue),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
    );
  }

  // ---------------------------------------------------------------------------
  // Historique
  // ---------------------------------------------------------------------------
  Widget _sectionHistorique(DossierSuiviProvider provider) {
    return _carte(
      titre: 'Historique personnel',
      icone: Icons.history,
      peutAjouter: false,
      onAjouter: () {},
      vide: 'Aucun événement dans l\'historique.',
      enfants: [
        for (final e in provider.historique) _entreeHistorique(e),
      ],
    );
  }

  Widget _entreeHistorique(EvenementDossier e) {
    final couleur = _couleurEvenement(e.categorie);
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: couleur.withValues(alpha: 0.15),
        child: Icon(_iconeEvenement(e.categorie), size: 18, color: couleur),
      ),
      title: Text(e.titre),
      subtitle: _sousTitre([
        _ligneDate('Date', e.date),
        kCategoriesEvenement[e.categorie] ?? '',
        if ((e.detail ?? '').trim().isNotEmpty) e.detail!,
      ]),
      isThreeLine: true,
    );
  }

  // ---------------------------------------------------------------------------
  // Carte de section
  // ---------------------------------------------------------------------------
  Widget _carte({
    required String titre,
    required IconData icone,
    required bool peutAjouter,
    required VoidCallback onAjouter,
    required List<Widget> enfants,
    required String vide,
    String libelleAjouter = 'Ajouter',
  }) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 4, 0),
              child: Row(
                children: [
                  Icon(icone, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(titre, style: theme.textTheme.titleSmall),
                  ),
                  if (peutAjouter)
                    TextButton.icon(
                      onPressed: onAjouter,
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(libelleAjouter),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (enfants.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
                child: Text(vide, style: theme.textTheme.bodySmall),
              )
            else
              ...enfants,
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Formulaires
  // ---------------------------------------------------------------------------
  Future<void> _formParcours([DossierParcours? entree]) async {
    final date = TextEditingController(text: entree?.date ?? '');
    final libelle = TextEditingController(text: entree?.libelle ?? '');
    final certificat = TextEditingController(text: entree?.certificat ?? '');
    final lieu = TextEditingController(text: entree?.lieu ?? '');
    final duree = TextEditingController(text: entree?.duree ?? '');
    final observation =
        TextEditingController(text: entree?.observation ?? '');
    var type = entree?.type ?? TypeParcours.mission;
    String? erreur;
    final provider = context.read<DossierSuiviProvider>();
    final auth = context.read<AuthProvider>();

    final enregistre = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(entree == null
              ? 'Nouvelle entrée de parcours'
              : 'Modifier le parcours'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<TypeParcours>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: [
                      for (final t in TypeParcours.values)
                        DropdownMenuItem(
                            value: t, child: Text(kTypesParcours[t] ?? t.name)),
                    ],
                    onChanged: (v) => setD(() => type = v ?? type),
                  ),
                  _champDate(date, 'Date'),
                  TextField(
                    controller: libelle,
                    decoration: const InputDecoration(
                        labelText: 'Libellé (mission, stage, activité...) *'),
                  ),
                  TextField(
                    controller: certificat,
                    decoration: const InputDecoration(
                        labelText: 'Certificat obtenu'),
                  ),
                  TextField(
                    controller: lieu,
                    decoration: const InputDecoration(labelText: 'Lieu'),
                  ),
                  TextField(
                    controller: duree,
                    decoration: const InputDecoration(
                        labelText: 'Durée', hintText: 'ex : 3 mois'),
                  ),
                  TextField(
                    controller: observation,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'Observation'),
                  ),
                  if (erreur != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(erreur!,
                          style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                if (libelle.text.trim().isEmpty) {
                  setD(() => erreur = 'Le libellé est obligatoire.');
                  return;
                }
                await provider.enregistrerParcours(
                  DossierParcours(
                    id: entree?.id,
                    militaireId: _militaireId,
                    date: _texteOuNull(date.text),
                    type: type,
                    libelle: libelle.text.trim(),
                    certificat: _texteOuNull(certificat.text),
                    lieu: _texteOuNull(lieu.text),
                    duree: _texteOuNull(duree.text),
                    observation: _texteOuNull(observation.text),
                  ),
                  utilisateurId: auth.user?.id,
                  utilisateurNom: auth.user?.nomComplet,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    date.dispose();
    libelle.dispose();
    certificat.dispose();
    lieu.dispose();
    duree.dispose();
    observation.dispose();
    if (enregistre == true) _snack('Parcours enregistré.');
  }

  Future<void> _formPunition([DossierPunition? entree]) async {
    final date = TextEditingController(text: entree?.date ?? '');
    final motif = TextEditingController(text: entree?.motif ?? '');
    final sanction = TextEditingController(text: entree?.sanction ?? '');
    final duree = TextEditingController(text: entree?.duree ?? '');
    final autorite = TextEditingController(text: entree?.autorite ?? '');
    final reference = TextEditingController(text: entree?.reference ?? '');
    final observation =
        TextEditingController(text: entree?.observation ?? '');
    String? erreur;
    final provider = context.read<DossierSuiviProvider>();
    final auth = context.read<AuthProvider>();

    final enregistre = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(entree == null
              ? 'Nouvelle punition'
              : 'Modifier la punition'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _champDate(date, 'Date'),
                  TextField(
                    controller: motif,
                    decoration: const InputDecoration(
                        labelText: 'Motif de la punition *'),
                  ),
                  TextField(
                    controller: sanction,
                    decoration: const InputDecoration(
                        labelText: 'Sanction infligée'),
                  ),
                  TextField(
                    controller: duree,
                    decoration: const InputDecoration(labelText: 'Durée'),
                  ),
                  TextField(
                    controller: autorite,
                    decoration: const InputDecoration(
                        labelText: 'Autorité ayant statué'),
                  ),
                  TextField(
                    controller: reference,
                    decoration: const InputDecoration(
                        labelText: 'Référence / décision'),
                  ),
                  TextField(
                    controller: observation,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'Observation'),
                  ),
                  if (erreur != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(erreur!,
                          style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                if (motif.text.trim().isEmpty) {
                  setD(() => erreur = 'Le motif est obligatoire.');
                  return;
                }
                await provider.enregistrerPunition(
                  DossierPunition(
                    id: entree?.id,
                    militaireId: _militaireId,
                    date: _texteOuNull(date.text),
                    motif: motif.text.trim(),
                    sanction: _texteOuNull(sanction.text),
                    duree: _texteOuNull(duree.text),
                    autorite: _texteOuNull(autorite.text),
                    reference: _texteOuNull(reference.text),
                    observation: _texteOuNull(observation.text),
                  ),
                  utilisateurId: auth.user?.id,
                  utilisateurNom: auth.user?.nomComplet,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    for (final c in [
      date,
      motif,
      sanction,
      duree,
      autorite,
      reference,
      observation,
    ]) {
      c.dispose();
    }
    if (enregistre == true) _snack('Punition enregistrée.');
  }

  Future<void> _formMedical([DossierMedical? entree]) async {
    final date = TextEditingController(text: entree?.date ?? '');
    final maladie = TextEditingController(text: entree?.maladie ?? '');
    final traitement = TextEditingController(text: entree?.traitement ?? '');
    final infos = TextEditingController(text: entree?.infos ?? '');
    final medecin = TextEditingController(text: entree?.medecin ?? '');
    String? aptitude = (entree?.aptitude ?? '').trim().isEmpty
        ? null
        : entree!.aptitude;
    String? erreur;
    final provider = context.read<DossierSuiviProvider>();
    final auth = context.read<AuthProvider>();

    final enregistre = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(entree == null
              ? 'Nouvelle entrée médicale'
              : 'Modifier l\'entrée médicale'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _champDate(date, 'Date'),
                  TextField(
                    controller: maladie,
                    decoration:
                        const InputDecoration(labelText: 'Maladie *'),
                  ),
                  TextField(
                    controller: traitement,
                    decoration: const InputDecoration(
                        labelText: 'Traitement obtenu'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: aptitude,
                    decoration: const InputDecoration(labelText: 'Aptitude'),
                    items: [
                      for (final a in kAptitudesMedicales)
                        DropdownMenuItem(value: a, child: Text(a)),
                    ],
                    onChanged: (v) => setD(() => aptitude = v),
                  ),
                  TextField(
                    controller: medecin,
                    decoration: const InputDecoration(
                        labelText: 'Médecin / structure'),
                  ),
                  TextField(
                    controller: infos,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'Informations complémentaires'),
                  ),
                  if (erreur != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(erreur!,
                          style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                if (maladie.text.trim().isEmpty) {
                  setD(() => erreur = 'La maladie est obligatoire.');
                  return;
                }
                await provider.enregistrerMedical(
                  DossierMedical(
                    id: entree?.id,
                    militaireId: _militaireId,
                    date: _texteOuNull(date.text),
                    maladie: maladie.text.trim(),
                    traitement: _texteOuNull(traitement.text),
                    infos: _texteOuNull(infos.text),
                    aptitude: _texteOuNull(aptitude),
                    medecin: _texteOuNull(medecin.text),
                  ),
                  utilisateurId: auth.user?.id,
                  utilisateurNom: auth.user?.nomComplet,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    for (final c in [date, maladie, traitement, infos, medecin]) {
      c.dispose();
    }
    if (enregistre == true) _snack('Entrée médicale enregistrée.');
  }

  Future<void> _formNotation([DossierNotation? entree]) async {
    final periode = TextEditingController(
        text: entree?.periode ?? _periodeCourante());
    final note = TextEditingController(
        text: entree?.note == null ? '' : _nombre(entree!.note!));
    final appreciation =
        TextEditingController(text: entree?.appreciation ?? '');
    final forces = TextEditingController(text: entree?.forces ?? '');
    final faiblesses = TextEditingController(text: entree?.faiblesses ?? '');
    final evaluateur = TextEditingController(text: entree?.evaluateur ?? '');
    final date = TextEditingController(text: entree?.date ?? '');
    String? erreur;
    final provider = context.read<DossierSuiviProvider>();
    final auth = context.read<AuthProvider>();

    final enregistre = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(entree == null
              ? 'Nouvelle notation mensuelle'
              : 'Modifier la notation'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: periode,
                    decoration: const InputDecoration(
                      labelText: 'Période *',
                      hintText: 'AAAA-MM',
                    ),
                  ),
                  TextField(
                    controller: note,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Note /20 *',
                      hintText: 'ex : 15 ou 15,5',
                    ),
                  ),
                  TextField(
                    controller: appreciation,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'Appréciation'),
                  ),
                  TextField(
                    controller: forces,
                    maxLines: 2,
                    decoration: const InputDecoration(
                        labelText: 'Forces (manière habituelle de servir)'),
                  ),
                  TextField(
                    controller: faiblesses,
                    maxLines: 2,
                    decoration: const InputDecoration(
                        labelText:
                            'Faiblesses (manière habituelle de servir)'),
                  ),
                  TextField(
                    controller: evaluateur,
                    decoration:
                        const InputDecoration(labelText: 'Évaluateur'),
                  ),
                  _champDate(date, 'Date de notation'),
                  if (erreur != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(erreur!,
                          style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                final p = periode.text.trim();
                if (!_periodeValide(p)) {
                  setD(
                      () => erreur = 'Période attendue au format AAAA-MM.');
                  return;
                }
                final n =
                    double.tryParse(note.text.trim().replaceAll(',', '.'));
                if (n == null || n < 0 || n > 20) {
                  setD(() =>
                      erreur = 'La note doit être comprise entre 0 et 20.');
                  return;
                }
                await provider.enregistrerNotation(
                  DossierNotation(
                    id: entree?.id,
                    militaireId: _militaireId,
                    periode: p,
                    note: n,
                    appreciation: _texteOuNull(appreciation.text),
                    forces: _texteOuNull(forces.text),
                    faiblesses: _texteOuNull(faiblesses.text),
                    evaluateur: _texteOuNull(evaluateur.text),
                    date: _texteOuNull(date.text),
                  ),
                  utilisateurId: auth.user?.id,
                  utilisateurNom: auth.user?.nomComplet,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    for (final c in [
      periode,
      note,
      appreciation,
      forces,
      faiblesses,
      evaluateur,
      date,
    ]) {
      c.dispose();
    }
    if (enregistre == true) _snack('Notation enregistrée.');
  }

  Future<void> _formDotation([DossierDotation? entree]) async {
    final dotation =
        entree ?? context.read<DossierSuiviProvider>().dotation;
    final arme =
        TextEditingController(text: dotation?.armeIndividuelle ?? '');
    final tenue = TextEditingController();
    final tenues = <String>[...?dotation?.tenues];
    String? erreur;
    final provider = context.read<DossierSuiviProvider>();
    final auth = context.read<AuthProvider>();

    void ajouterTenue(StateSetter setD) {
      final valeur = tenue.text.trim();
      if (valeur.isEmpty) return;
      if (!tenues.contains(valeur)) {
        setD(() => tenues.add(valeur));
      }
      tenue.clear();
    }

    final enregistre = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(dotation == null
              ? 'Nouvelle dotation'
              : 'Modifier la dotation'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: arme,
                    decoration: const InputDecoration(
                      labelText: 'Arme individuelle',
                      hintText: 'Numéro de l\'arme individuelle',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Tenues possédées',
                      style: Theme.of(ctx).textTheme.labelLarge),
                  const SizedBox(height: 6),
                  if (tenues.isEmpty)
                    Text('Aucune tenue ajoutée.',
                        style: Theme.of(ctx).textTheme.bodySmall)
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (var i = 0; i < tenues.length; i++)
                          InputChip(
                            label: Text(tenues[i]),
                            onDeleted: () => setD(() => tenues.removeAt(i)),
                          ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tenue,
                          decoration: const InputDecoration(
                            labelText: 'Ajouter une tenue',
                            hintText: 'ex : Tenue de combat',
                          ),
                          onSubmitted: (_) => ajouterTenue(setD),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: () => ajouterTenue(setD),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Ajouter'),
                      ),
                    ],
                  ),
                  if (erreur != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(erreur!,
                          style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                if (arme.text.trim().isEmpty && tenues.isEmpty) {
                  setD(() => erreur =
                      'Renseignez l\'arme individuelle ou au moins une tenue.');
                  return;
                }
                await provider.enregistrerDotation(
                  DossierDotation(
                    id: dotation?.id,
                    militaireId: _militaireId,
                    armeIndividuelle: _texteOuNull(arme.text),
                    tenues: tenues,
                  ),
                  utilisateurId: auth.user?.id,
                  utilisateurNom: auth.user?.nomComplet,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    arme.dispose();
    tenue.dispose();
    if (enregistre == true) _snack('Dotation enregistrée.');
  }

  // ---------------------------------------------------------------------------
  // Petits utilitaires d'interface
  // ---------------------------------------------------------------------------
  int? get _utilisateurId => context.read<AuthProvider>().user?.id;
  String? get _utilisateurNom => context.read<AuthProvider>().user?.nomComplet;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _menu({
    required VoidCallback onEditer,
    required VoidCallback onSupprimer,
  }) {
    return PopupMenuButton<String>(
      tooltip: 'Actions',
      onSelected: (v) {
        if (v == 'modifier') {
          onEditer();
        } else if (v == 'supprimer') {
          onSupprimer();
        }
      },
      itemBuilder: (ctx) => const [
        PopupMenuItem(
          value: 'modifier',
          child: ListTile(
              dense: true,
              leading: Icon(Icons.edit),
              title: Text('Modifier')),
        ),
        PopupMenuItem(
          value: 'supprimer',
          child: ListTile(
              dense: true,
              leading: Icon(Icons.delete_outline),
              title: Text('Supprimer')),
        ),
      ],
    );
  }

  Future<void> _supprimer(
    String message,
    Future<void> Function() action,
  ) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer'),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirme != true) return;
    await action();
    _snack('Entrée supprimée.');
  }

  Widget _sousTitre(List<String> lignes) {
    final texte = lignes
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join('\n');
    return Text(texte.isEmpty ? '-' : texte);
  }

  String _ligneDate(String libelle, String? date) {
    final d = formatDateFr(date);
    return d.isEmpty || d == '-' ? '' : '$libelle : $d';
  }

  Widget _champDate(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: 'AAAA-MM-JJ',
        suffixIcon: IconButton(
          tooltip: 'Choisir une date',
          icon: const Icon(Icons.calendar_today, size: 18),
          onPressed: () => _choisirDate(controller),
        ),
      ),
    );
  }

  Future<void> _choisirDate(TextEditingController controller) async {
    final actuelle = _dateDepuisIso(controller.text) ?? DateTime.now();
    final choisie = await showDatePicker(
      context: context,
      initialDate: actuelle,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
    );
    if (choisie != null) {
      controller.text = _iso(choisie);
    }
  }

  static String? _texteOuNull(String? texte) {
    final v = (texte ?? '').trim();
    return v.isEmpty ? null : v;
  }

  static DateTime? _dateDepuisIso(String? texte) {
    final v = (texte ?? '').trim();
    if (v.isEmpty) return null;
    return DateTime.tryParse(v);
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _periodeCourante() {
    final d = DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}';
  }

  static bool _periodeValide(String periode) {
    final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(periode.trim());
    if (m == null) return false;
    final mois = int.tryParse(m.group(2)!);
    return mois != null && mois >= 1 && mois <= 12;
  }

  static String _nombre(double valeur) {
    final entier = valeur == valeur.roundToDouble();
    return valeur.toStringAsFixed(entier ? 0 : 1);
  }

  IconData _iconeParcours(TypeParcours type) {
    switch (type) {
      case TypeParcours.mission:
        return Icons.flight_takeoff;
      case TypeParcours.stage:
        return Icons.school;
      case TypeParcours.qualification:
        return Icons.military_tech;
      case TypeParcours.activite:
        return Icons.event;
    }
  }

  IconData _iconeEvenement(CategorieEvenement categorie) {
    switch (categorie) {
      case CategorieEvenement.parcours:
        return Icons.route;
      case CategorieEvenement.punition:
        return Icons.gavel;
      case CategorieEvenement.medical:
        return Icons.local_hospital;
      case CategorieEvenement.permission:
        return Icons.beach_access;
      case CategorieEvenement.notation:
        return Icons.star;
    }
  }

  Color _couleurEvenement(CategorieEvenement categorie) {
    switch (categorie) {
      case CategorieEvenement.parcours:
        return Colors.blue;
      case CategorieEvenement.punition:
        return Colors.red;
      case CategorieEvenement.medical:
        return Colors.teal;
      case CategorieEvenement.permission:
        return Colors.orange;
      case CategorieEvenement.notation:
        return Colors.amber.shade800;
    }
  }
}
