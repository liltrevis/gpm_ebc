import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/rbac.dart';
import '../models/dossier_suivi.dart';
import '../models/personnel.dart';
import '../providers/auth_provider.dart';
import '../providers/dossier_suivi_provider.dart';

/// Dossier de suivi individuel : parcours (missions/stages/qualifications),
/// punitions, dossier medical, notations mensuelles (/20) et historique.
class DossierSuiviScreen extends StatefulWidget {
  final Personnel personnel;
  const DossierSuiviScreen({super.key, required this.personnel});

  @override
  State<DossierSuiviScreen> createState() => _DossierSuiviScreenState();
}

class _DossierSuiviScreenState extends State<DossierSuiviScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _onglets = [
    'Parcours',
    'Punitions',
    'Médical',
    'Notations',
    'Historique',
  ];

  late final TabController _tab;
  bool _premierChargement = true;

  int get _militaireId => widget.personnel.id!;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: _onglets.length, vsync: this);
    _tab.addListener(_rafraichirFab);
    WidgetsBinding.instance.addPostFrameCallback((_) => _charger());
  }

  @override
  void dispose() {
    _tab.removeListener(_rafraichirFab);
    _tab.dispose();
    super.dispose();
  }

  void _rafraichirFab() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _charger() async {
    await context.read<DossierSuiviProvider>().charger(_militaireId);
    if (mounted) setState(() => _premierChargement = false);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DossierSuiviProvider>();
    final auth = context.watch<AuthProvider>();
    final peutModifier = auth.peut(Perm.dossierUpdate);
    final peutMedical = auth.peut(Perm.dossierMedical);
    final charger = provider.loading && _premierChargement;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dossier de suivi'),
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabs: [for (final o in _onglets) Tab(text: o)],
        ),
      ),
      floatingActionButton: peutModifier && _tab.index < 4
          ? FloatingActionButton.extended(
              onPressed: () => _ajouter(_tab.index),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter'),
            )
          : null,
      body: charger
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _entete(context, provider),
                Expanded(
                  child: TabBarView(
                    controller: _tab,
                    children: [
                      _listeParcours(provider, peutModifier),
                      _listePunitions(provider, peutModifier),
                      peutMedical
                          ? _listeMedical(provider, peutModifier)
                          : _accesRefuse(),
                      _listeNotations(provider, peutModifier),
                      _historique(provider),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  // ---------------------------------------------------------------------------
  // Entete
  // ---------------------------------------------------------------------------
  Widget _entete(BuildContext context, DossierSuiviProvider provider) {
    final p = widget.personnel;
    final derniere = provider.derniereNotation;
    final sousTitre = [
      if ((p.gradeLibelle ?? p.gradeCode ?? '').isNotEmpty)
        p.gradeLibelle ?? p.gradeCode ?? '',
      if ((p.matricule ?? '').isNotEmpty) p.matricule ?? '',
      if ((p.sectionLibelle ?? '').isNotEmpty) p.sectionLibelle ?? '',
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              child: Text((p.gradeCode ?? '?').substring(0, 1)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.nomPrenoms,
                      style: Theme.of(context).textTheme.titleMedium),
                  if (sousTitre.isNotEmpty)
                    Text(sousTitre,
                        style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    children: [
                      _compteur('Parcours', provider.parcours.length),
                      _compteur('Punitions', provider.punitions.length),
                      _compteur('Médical', provider.medical.length),
                      _compteur('Notations', provider.notations.length),
                    ],
                  ),
                ],
              ),
            ),
            if (derniere?.note != null)
              Column(
                children: [
                  Text('Note',
                      style: Theme.of(context).textTheme.bodySmall),
                  Text(
                    noteSur20(derniere!.note),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _compteur(String libelle, int valeur) {
    return Text('$libelle : $valeur',
        style: Theme.of(context).textTheme.bodySmall);
  }

  Widget _accesRefuse() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Accès au dossier médical non autorisé.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Onglet Parcours
  // ---------------------------------------------------------------------------
  Widget _listeParcours(DossierSuiviProvider provider, bool peutModifier) {
    if (provider.parcours.isEmpty) {
      return _vide('Aucune mission, stage ou qualification enregistrée.');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
      itemCount: provider.parcours.length,
      itemBuilder: (context, i) {
        final e = provider.parcours[i];
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Icon(_iconeParcours(e.type))),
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
                        utilisateurId: context.read<AuthProvider>().user?.id,
                        utilisateurNom:
                            context.read<AuthProvider>().user?.nomComplet,
                      ),
                    ),
                  )
                : null,
            onTap: peutModifier ? () => _formParcours(e) : null,
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Onglet Punitions
  // ---------------------------------------------------------------------------
  Widget _listePunitions(DossierSuiviProvider provider, bool peutModifier) {
    if (provider.punitions.isEmpty) {
      return _vide('Aucune punition enregistrée.');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
      itemCount: provider.punitions.length,
      itemBuilder: (context, i) {
        final e = provider.punitions[i];
        final titre = (e.motif ?? '').trim().isEmpty ? 'Punition' : e.motif!;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.errorContainer,
              child: Icon(Icons.gavel,
                  color: Theme.of(context).colorScheme.onErrorContainer),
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
                        utilisateurId: context.read<AuthProvider>().user?.id,
                        utilisateurNom:
                            context.read<AuthProvider>().user?.nomComplet,
                      ),
                    ),
                  )
                : null,
            onTap: peutModifier ? () => _formPunition(e) : null,
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Onglet Medical
  // ---------------------------------------------------------------------------
  Widget _listeMedical(DossierSuiviProvider provider, bool peutModifier) {
    if (provider.medical.isEmpty) {
      return _vide('Aucune entrée au dossier médical.');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
      itemCount: provider.medical.length,
      itemBuilder: (context, i) {
        final e = provider.medical[i];
        final titre =
            (e.maladie ?? '').trim().isEmpty ? 'Consultation' : e.maladie!;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.tertiaryContainer,
              child: Icon(Icons.local_hospital,
                  color: Theme.of(context).colorScheme.onTertiaryContainer),
            ),
            title: Text(titre),
            subtitle: _sousTitre([
              _ligneDate('Date', e.date),
              if ((e.aptitude ?? '').trim().isNotEmpty)
                'Aptitude : ${e.aptitude}',
              if ((e.traitement ?? '').trim().isNotEmpty)
                'Traitement : ${e.traitement}',
              if ((e.medecin ?? '').trim().isNotEmpty)
                'Médecin : ${e.medecin}',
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
                        utilisateurId: context.read<AuthProvider>().user?.id,
                        utilisateurNom:
                            context.read<AuthProvider>().user?.nomComplet,
                      ),
                    ),
                  )
                : null,
            onTap: peutModifier ? () => _formMedical(e) : null,
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Onglet Notations
  // ---------------------------------------------------------------------------
  Widget _listeNotations(DossierSuiviProvider provider, bool peutModifier) {
    final derniere = provider.derniereNotation;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
      children: [
        Card(
          color: Theme.of(context).colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Manière habituelle de servir',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                if (derniere == null)
                  const Text('Aucune appréciation enregistrée.')
                else ...[
                  if ((derniere.forces ?? '').trim().isNotEmpty)
                    _appreciation('Forces', derniere.forces!),
                  if ((derniere.faiblesses ?? '').trim().isNotEmpty)
                    _appreciation('Faiblesses', derniere.faiblesses!),
                  if ((derniere.appreciation ?? '').trim().isNotEmpty)
                    _appreciation('Appréciation', derniere.appreciation!),
                ],
              ],
            ),
          ),
        ),
        if (provider.notations.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text('Aucune notation mensuelle.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium),
          )
        else
          for (final e in provider.notations)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(Icons.star,
                      color:
                          Theme.of(context).colorScheme.onPrimaryContainer),
                ),
                title: Text(libellePeriode(e.periode)),
                subtitle: _sousTitre([
                  if (e.note != null) 'Note : ${noteSur20(e.note)}',
                  if ((e.appreciation ?? '').trim().isNotEmpty)
                    e.appreciation!,
                  if ((e.evaluateur ?? '').trim().isNotEmpty)
                    'Évaluateur : ${e.evaluateur}',
                  _ligneDate('Date', e.date),
                ]),
                trailing: peutModifier
                    ? _menu(
                        onEditer: () => _formNotation(e),
                        onSupprimer: () => _supprimer(
                          'Supprimer cette notation ?',
                          () => provider.supprimerNotation(
                            e.id!,
                            utilisateurId:
                                context.read<AuthProvider>().user?.id,
                            utilisateurNom:
                                context.read<AuthProvider>().user?.nomComplet,
                          ),
                        ),
                      )
                    : null,
                onTap: peutModifier ? () => _formNotation(e) : null,
              ),
            ),
      ],
    );
  }

  Widget _appreciation(String libelle, String valeur) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text.rich(TextSpan(children: [
        TextSpan(
            text: '$libelle : ',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        TextSpan(text: valeur),
      ])),
    );
  }

  // ---------------------------------------------------------------------------
  // Onglet Historique
  // ---------------------------------------------------------------------------
  Widget _historique(DossierSuiviProvider provider) {
    if (provider.historique.isEmpty) {
      return _vide('Aucun événement dans l\'historique.');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
      itemCount: provider.historique.length,
      itemBuilder: (context, i) {
        final e = provider.historique[i];
        final couleur = _couleurEvenement(e.categorie);
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: couleur.withValues(alpha: 0.15),
              child: Icon(_iconeEvenement(e.categorie), color: couleur),
            ),
            title: Text(e.titre),
            subtitle: _sousTitre([
              _ligneDate('Date', e.date),
              kCategoriesEvenement[e.categorie] ?? '',
              if ((e.detail ?? '').trim().isNotEmpty) e.detail!,
            ]),
            isThreeLine: true,
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Ajout / edition
  // ---------------------------------------------------------------------------
  void _ajouter(int onglet) {
    switch (onglet) {
      case 0:
        _formParcours();
        break;
      case 1:
        _formPunition();
        break;
      case 2:
        _formMedical();
        break;
      case 3:
        _formNotation();
        break;
    }
  }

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
          title: Text(entree == null ? 'Nouvelle entrée de parcours' : 'Modifier le parcours'),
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
                onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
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
          title: Text(entree == null ? 'Nouvelle punition' : 'Modifier la punition'),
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
                onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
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
    for (final c in [date, motif, sanction, duree, autorite, reference, observation]) {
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
                    decoration:
                        const InputDecoration(labelText: 'Aptitude'),
                    items: [
                      for (final a in kAptitudesMedicales)
                        DropdownMenuItem(value: a, child: Text(a)),
                    ],
                    onChanged: (v) => setD(() => aptitude = v),
                  ),
                  TextField(
                    controller: medecin,
                    decoration:
                        const InputDecoration(labelText: 'Médecin / structure'),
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
                onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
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
                onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                final p = periode.text.trim();
                if (!_periodeValide(p)) {
                  setD(() =>
                      erreur = 'Période attendue au format AAAA-MM.');
                  return;
                }
                final n = double.tryParse(note.text.trim().replaceAll(',', '.'));
                if (n == null || n < 0 || n > 20) {
                  setD(() => erreur = 'La note doit être comprise entre 0 et 20.');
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

  // ---------------------------------------------------------------------------
  // Petits utilitaires d'interface
  // ---------------------------------------------------------------------------
  Widget _vide(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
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
    return d.isEmpty ? '' : '$libelle : $d';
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
