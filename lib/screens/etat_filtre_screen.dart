import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/champs_personnel.dart';
import '../core/colonnes_etat.dart';
import '../core/criteres_personnel.dart';
import '../core/etats.dart';
import '../core/positions.dart';
import '../models/personnel.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/personnel_provider.dart';
import '../providers/referentiel_provider.dart';
import '../services/excel_service.dart';
import '../services/pdf_service.dart';
import '../services/word_service.dart';
import '../widgets/colonnes_etat_dialog.dart';

/// Composition d'un etat a la demande a partir des informations du personnel.
class EtatFiltreScreen extends StatefulWidget {
  const EtatFiltreScreen({super.key});

  @override
  State<EtatFiltreScreen> createState() => _EtatFiltreScreenState();
}

class _EtatFiltreScreenState extends State<EtatFiltreScreen> {
  final _nom = TextEditingController();
  final _duree = TextEditingController();
  final List<_CritereUi> _lignes = [];
  ConjonctionCritere _conjonction = ConjonctionCritere.et;
  List<Personnel> _membres = [];
  bool _loading = true;
  int _prochainId = 1;

  @override
  void initState() {
    super.initState();
    _lignes.add(_nouvelleLigne());
    _charger();
  }

  @override
  void dispose() {
    _nom.dispose();
    _duree.dispose();
    for (final ligne in _lignes) {
      ligne.dispose();
    }
    super.dispose();
  }

  Future<void> _charger() async {
    final personnel = context.read<PersonnelProvider>();
    final ref = context.read<ReferentielProvider>();
    final membres = await personnel.listerPourEtat();
    if (!ref.charge) await ref.charger();
    if (!mounted) return;
    setState(() {
      _membres = membres;
      _loading = false;
    });
  }

  _CritereUi _nouvelleLigne() {
    final champ = champParLibelle('MUGEFCI') ?? kChampsPersonnel.first;
    final operateurs = operateursPourChamp(champ);
    return _CritereUi(
      id: _prochainId++,
      champ: champ,
      operateur: operateurs.first,
    );
  }

  void _ajouterLigne() {
    setState(() => _lignes.add(_nouvelleLigne()));
  }

  void _supprimerLigne(_CritereUi ligne) {
    if (_lignes.length == 1) return;
    setState(() {
      _lignes.remove(ligne);
      ligne.dispose();
    });
  }

  bool _critereComplet(_CritereUi ligne) {
    if (operateurSansValeur(ligne.operateur)) return true;
    return ligne.valeur.text.trim().isNotEmpty;
  }

  FiltrePersonnel get _filtre => FiltrePersonnel(
        conjonction: _conjonction,
        criteres: [
          for (final ligne in _lignes)
            if (_critereComplet(ligne))
              CriterePersonnel(
                champ: ligne.champ,
                operateur: ligne.operateur,
                valeur: ligne.valeur.text.trim(),
              ),
        ],
      );

  List<Personnel> get _resultats {
    final filtre = _filtre;
    if (filtre.criteres.isEmpty) return const [];
    return filtre.appliquer(_membres);
  }

  List<Map<String, Object?>> _construireConcernes() {
    final res = <Map<String, Object?>>[];
    final resultats = _resultats;
    for (var i = 0; i < resultats.length; i++) {
      final p = resultats[i];
      res.add(concernesDepuisPersonnel(
        p,
        i + 1,
        position: p.position,
        precision: p.positionPrecision,
      ));
    }
    return res;
  }

  String get _titre {
    final nom = _nom.text.trim();
    return nom.isEmpty ? 'Etat a la demande' : nom;
  }

  String? get _dureeValeur {
    final v = _duree.text.trim();
    return v.isEmpty ? null : v;
  }

  String _slug(String texte) => texte
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('à', 'a')
      .replaceAll(' ', '_')
      .replaceAll(RegExp(r'[^A-Za-z0-9_]'), '');

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _enregistrer() async {
    final nom = _nom.text.trim();
    if (nom.isEmpty) {
      _snack("Saisissez le nom de l'etat.");
      return;
    }
    final filtre = _filtre;
    if (filtre.criteres.isEmpty) {
      _snack('Ajoutez au moins une condition complete.');
      return;
    }
    if (_resultats.isEmpty) {
      _snack('Aucun militaire ne correspond a ces conditions.');
      return;
    }
    final auth = context.read<AuthProvider>();
    await context.read<DashboardProvider>().genererEtat(
          type: kTypeFiltre,
          nom: nom,
          duree: _dureeValeur,
          concernes: _construireConcernes(),
          contenuSupplementaire: {'filtre': filtre.toJson()},
          utilisateurId: auth.user?.id,
        );
    if (!mounted) return;
    _snack('Etat "$nom" enregistre (${_resultats.length} personne(s)).');
    Navigator.of(context).pop(true);
  }

  Future<void> _exporter() async {
    if (_resultats.isEmpty) {
      _snack('Aucun militaire ne correspond a ces conditions.');
      return;
    }
    final choix = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Exporter',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('PDF'),
              onTap: () => Navigator.pop(ctx, 'pdf'),
            ),
            ListTile(
              leading: const Icon(Icons.table_chart),
              title: const Text('Excel'),
              onTap: () => Navigator.pop(ctx, 'excel'),
            ),
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('Word'),
              onTap: () => Navigator.pop(ctx, 'word'),
            ),
          ],
        ),
      ),
    );
    if (choix == null || !mounted) return;
    final colonnes = await choisirColonnesEtat(
      context,
      preselection: {
        ...colonnesParDefaut().map((c) => c.cle),
        for (final critere in _filtre.criteres) _cleColonne(critere.champ),
      },
    );
    if (colonnes == null) return;
    final concernes = _construireConcernes();
    final sousTitre = 'Filtre - ${_filtre.resume}'
        '${_dureeValeur == null ? '' : ' - Durée ${_dureeValeur!}'}';
    try {
      switch (choix) {
        case 'pdf':
          final bytes = await PdfService.etatListe(
            _titre,
            sousTitre: sousTitre,
            concernes: concernes,
            colonnes: colonnes,
          );
          await PdfService.partager(bytes, '${_slug(_titre)}.pdf');
          break;
        case 'excel':
          final path = await ExcelService.etatListe(
            _titre,
            concernes: concernes,
            colonnes: colonnes,
            nomFichier: _slug(_titre),
          );
          if (mounted) _snack('Export Excel: $path');
          break;
        case 'word':
          final path = await WordService.etat(
            _titre,
            sousTitre: sousTitre,
            concernes: concernes,
            colonnes: colonnes,
            nomFichier: _slug(_titre),
          );
          if (mounted) _snack('Export Word: $path');
          break;
      }
    } catch (e) {
      if (mounted) _snack('Export impossible: $e');
    }
  }

  String _cleColonne(ChampPersonnel champ) {
    switch (champ.libelle) {
      case 'GRADE':
        return 'grade';
      case 'NOM ET PRENOMS':
        return 'nom';
      case 'ESCADRON':
        return 'escadron';
      case 'PELOTON':
        return 'peloton';
      case 'FONCTION':
        return 'fonction';
      case 'POSITION':
        return 'position';
      case 'CATEGORIE':
        return 'categorie';
      case 'SITUATION MATRIMONIALE':
        return 'situation_matrimoniale';
      case 'DOMAINE':
        return 'domaine';
      case 'GROUPE SANGUIN':
        return 'groupe_sanguin';
    }
    return champ.colonne ?? '';
  }

  List<String> _optionsChamp(ChampPersonnel champ, ReferentielProvider ref) {
    switch (champ.tableRef) {
      case 'grades':
        return ref.grades.map((e) => e.libelle).toList();
      case 'categories':
        return ref.categories.map((e) => e.libelle).toList();
      case 'escadrons':
        return ref.escadrons.map((e) => e.libelle).toList();
      case 'sections':
        return ref.sections.map((e) => e.libelle).toList();
      case 'fonctions':
        return ref.fonctions.map((e) => e.libelle).toList();
      case 'groupesSanguins':
        return ref.groupesSanguins.map((e) => e.code).toList();
      case 'situationsMatrimoniales':
        return ref.situationsMatrimoniales.map((e) => e.libelle).toList();
      case 'domaines':
        return ref.domaines.map((e) => e.libelle).toList();
    }
    if (champ.type == TypeChamp.position) return kPositions;
    return const [];
  }

  List<DropdownMenuItem<ChampPersonnel>> _champsMenu() {
    final items = <DropdownMenuItem<ChampPersonnel>>[];
    for (final rubrique in kRubriquesChampsPersonnel) {
      items.add(DropdownMenuItem<ChampPersonnel>(
        enabled: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            rubrique.libelle.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ));
      for (final champ in rubrique.champs) {
        items.add(DropdownMenuItem<ChampPersonnel>(
          value: champ,
          child: Text(champ.libelle),
        ));
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final ref = context.watch<ReferentielProvider>();
    final resultats = _resultats;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Etat a la demande'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.tonalIcon(
              onPressed: _enregistrer,
              icon: const Icon(Icons.save, size: 18),
              label: const Text('Enregistrer'),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _nom,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: "Nom de l'etat *",
                    prefixIcon: Icon(Icons.description),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _duree,
                  decoration: const InputDecoration(
                    labelText: 'Duree',
                    hintText: 'ex : 15 jours - vide = indetermine',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text('Conditions',
                        style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    SegmentedButton<ConjonctionCritere>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ConjonctionCritere.et,
                          label: Text('ET'),
                        ),
                        ButtonSegment(
                          value: ConjonctionCritere.ou,
                          label: Text('OU'),
                        ),
                      ],
                      selected: {_conjonction},
                      onSelectionChanged: (selection) =>
                          setState(() => _conjonction = selection.first),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final ligne in _lignes) _carteCondition(ligne, ref),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _ajouterLigne,
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter une condition'),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.filter_alt),
                    title: Text(
                      _filtre.criteres.isEmpty
                          ? 'Renseignez au moins une condition.'
                          : '${resultats.length} militaire(s) concerne(s)',
                    ),
                    subtitle: Text(_filtre.resume),
                  ),
                ),
                const SizedBox(height: 8),
                if (resultats.isNotEmpty)
                  Card(
                    child: Column(
                      children: [
                        for (final p in resultats)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.person_outline, size: 20),
                            title: Text(p.nomPrenoms),
                            subtitle: Text(
                              '${p.gradeLibelle ?? p.gradeCode ?? ''} '
                              '${p.matricule ?? ''}',
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: resultats.isEmpty ? null : _exporter,
                    icon: const Icon(Icons.file_download),
                    label: const Text('Exporter'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _carteCondition(_CritereUi ligne, ReferentielProvider ref) {
    final operateurs = operateursPourChamp(ligne.champ);
    final options = _optionsChamp(ligne.champ, ref);
    final valeur = options.contains(ligne.valeur.text)
        ? ligne.valeur.text
        : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<ChampPersonnel>(
                    key: ValueKey('champ_${ligne.id}'),
                    initialValue: ligne.champ,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Information',
                      isDense: true,
                    ),
                    items: _champsMenu(),
                    onChanged: (champ) {
                      if (champ == null) return;
                      setState(() {
                        ligne.champ = champ;
                        ligne.operateur = operateursPourChamp(champ).first;
                        ligne.valeur.clear();
                      });
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'Supprimer',
                  onPressed:
                      _lignes.length == 1 ? null : () => _supprimerLigne(ligne),
                  icon: const Icon(Icons.delete_outline, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<OperateurCritere>(
              key: ValueKey('op_${ligne.id}_${ligne.champ.libelle}'),
              initialValue: ligne.operateur,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Condition',
                isDense: true,
              ),
              items: [
                for (final operateur in operateurs)
                  DropdownMenuItem(
                    value: operateur,
                    child: Text(kOperateursCritere[operateur] ?? operateur.name),
                  ),
              ],
              onChanged: (operateur) {
                if (operateur == null) return;
                setState(() {
                  ligne.operateur = operateur;
                  if (operateurSansValeur(operateur)) ligne.valeur.clear();
                });
              },
            ),
            if (!operateurSansValeur(ligne.operateur)) ...[
              const SizedBox(height: 8),
              if (options.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey(
                      'val_${ligne.id}_${ligne.champ.libelle}_${ligne.operateur.name}'),
                  initialValue: valeur,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Valeur',
                    isDense: true,
                  ),
                  items: [
                    for (final option in options)
                      DropdownMenuItem(value: option, child: Text(option)),
                  ],
                  onChanged: (v) => setState(() => ligne.valeur.text = v ?? ''),
                )
              else
                TextField(
                  controller: ligne.valeur,
                  keyboardType:
                      ligne.champ.type == TypeChamp.entier ||
                              ligne.champ.type == TypeChamp.nombre
                          ? TextInputType.number
                          : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: 'Valeur',
                    hintText: ligne.champ.type == TypeChamp.date
                        ? 'AAAA-MM-JJ'
                        : null,
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CritereUi {
  final int id;
  ChampPersonnel champ;
  OperateurCritere operateur;
  final TextEditingController valeur = TextEditingController();

  _CritereUi({
    required this.id,
    required this.champ,
    required this.operateur,
  });

  void dispose() => valeur.dispose();
}
