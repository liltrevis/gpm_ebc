import 'package:flutter/material.dart';

import '../services/edt_service.dart';
import '../services/export_document.dart';

/// Formulaire complet de création d'un Emploi du Temps.
///
/// Reprend la structure du modèle : titre, période, 7 créneaux horaires
/// modifiables, puis un jour = deux lignes (matières / instructeurs).
class EdtFormScreen extends StatefulWidget {
  const EdtFormScreen({super.key});

  @override
  State<EdtFormScreen> createState() => _EdtFormScreenState();
}

class _EdtFormScreenState extends State<EdtFormScreen> {
  final TextEditingController _titreCtrl =
      TextEditingController(text: 'EMPLOI DU TEMPS');
  late final List<TextEditingController> _horaireCtrls;
  late DateTime _debut;
  late DateTime _fin;
  late List<String> _horaires;
  final List<EdtJour> _jours = [];
  int _revision = 0;
  bool _generation = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _debut = DateTime(now.year, now.month, now.day);
    _fin = DateTime(now.year, now.month, now.day + 13);
    _horaires = List<String>.of(EdtService.horairesParDefaut);
    _horaireCtrls = [
      for (final h in _horaires) TextEditingController(text: h),
    ];
    _regenererJours();
  }

  @override
  void dispose() {
    _titreCtrl.dispose();
    for (final c in _horaireCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  String _cle(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Régénère les jours ouvrés de la période en conservant les saisies.
  void _regenererJours() {
    final existants = {for (final j in _jours) _cle(j.date): j};
    final jours = <EdtJour>[];
    for (final d in EdtService.joursOuvres(_debut, _fin)) {
      jours.add(existants[_cle(d)] ?? EdtJour(date: d));
    }
    _jours
      ..clear()
      ..addAll(jours);
  }

  Future<void> _choisirDate({required bool estDebut}) async {
    final initial = estDebut
        ? _debut
        : (_fin.isBefore(_debut) ? _debut : _fin);
    final choix = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: estDebut ? 'Début de la période' : 'Fin de la période',
    );
    if (choix == null) return;
    setState(() {
      if (estDebut) {
        _debut = DateTime(choix.year, choix.month, choix.day);
        if (_fin.isBefore(_debut)) {
          _fin = DateTime(_debut.year, _debut.month, _debut.day + 13);
        }
      } else {
        _fin = DateTime(choix.year, choix.month, choix.day);
        if (_fin.isBefore(_debut)) {
          _debut = DateTime(_fin.year, _fin.month, _fin.day - 13);
        }
      }
      _regenererJours();
      _revision++;
    });
  }

  Future<void> _ajouterJour() async {
    final initial = _jours.isEmpty ? _debut : _jours.last.date;
    final choix = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Ajouter un jour (week-end possible)',
    );
    if (choix == null) return;
    final date = DateTime(choix.year, choix.month, choix.day);
    if (_jours.any((j) => _cle(j.date) == _cle(date))) {
      _snack('Ce jour est déjà dans l\'emploi du temps.');
      return;
    }
    setState(() {
      _jours.add(EdtJour(date: date));
      _jours.sort((a, b) => a.date.compareTo(b.date));
      _revision++;
    });
  }

  void _supprimerJour(int index) {
    setState(() {
      _jours.removeAt(index);
      _revision++;
    });
  }

  void _copierVeille(int index) {
    if (index == 0) return;
    final source = _jours[index - 1];
    final cible = _jours[index];
    setState(() {
      cible.matieres = List<String>.of(source.matieres);
      cible.instructeurs = List<String>.of(source.instructeurs);
      _revision++;
    });
  }

  void _appliquerPremier() {
    if (_jours.isEmpty) return;
    final source = _jours.first;
    setState(() {
      for (var i = 1; i < _jours.length; i++) {
        _jours[i].matieres = List<String>.of(source.matieres);
        _jours[i].instructeurs = List<String>.of(source.instructeurs);
      }
      _revision++;
    });
  }

  void _viderTout() {
    setState(() {
      for (final j in _jours) {
        j.matieres = List<String>.filled(EdtService.nbCreneaux, '');
        j.instructeurs = List<String>.filled(EdtService.nbCreneaux, '');
      }
      _revision++;
    });
  }

  void _reinitialiserHoraires() {
    setState(() {
      _horaires = List<String>.of(EdtService.horairesParDefaut);
      for (var i = 0; i < _horaireCtrls.length; i++) {
        _horaireCtrls[i].text = _horaires[i];
      }
      _revision++;
    });
  }

  Future<void> _generer() async {
    if (_titreCtrl.text.trim().isEmpty) {
      _snack('Renseignez le titre de l\'emploi du temps.');
      return;
    }
    if (_jours.isEmpty) {
      _snack('Ajoutez au moins un jour.');
      return;
    }
    if (_horaires.any((h) => h.trim().isEmpty)) {
      _snack('Renseignez tous les créneaux horaires.');
      return;
    }

    setState(() => _generation = true);
    try {
      final data = EdtData(
        titre: _titreCtrl.text.trim(),
        debut: _debut,
        fin: _fin,
        horaires: List<String>.of(_horaires),
        jours: _jours.map((j) => j.copie()).toList(),
      );
      final bytes = await EdtService.genererEdt(data);
      final nom = 'EDT_${_dateFichier(_debut)}_${_dateFichier(_fin)}.docx';
      final exporte = await ExportDocument.word(bytes, nom);
      if (!mounted) return;
      _snack(exporte
          ? 'Emploi du temps généré : $nom'
          : 'Export annulé.');
    } catch (e) {
      if (mounted) _snack('Génération impossible : $e');
    } finally {
      if (mounted) setState(() => _generation = false);
    }
  }

  String _dateFichier(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Établir un emploi du temps'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Actions',
            onSelected: (v) {
              if (v == 'appliquer') {
                _appliquerPremier();
              } else if (v == 'vider') {
                _viderTout();
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem<String>(
                value: 'appliquer',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.copy_all),
                  title: Text('Appliquer le 1er jour à tous'),
                ),
              ),
              PopupMenuItem<String>(
                value: 'vider',
                child: ListTile(
                  dense: true,
                  leading: Icon(Icons.clear_all),
                  title: Text('Tout effacer'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _carteParametres(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Jours (${_jours.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: _ajouterJour,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter un jour'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (_jours.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.event_busy),
                title: Text('Aucun jour dans la période.'),
                subtitle: Text('Ajoutez un jour ou élargissez la période.'),
              ),
            )
          else
            for (var i = 0; i < _jours.length; i++) _carteJour(i),
          const SizedBox(height: 24),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _generation ? null : _generer,
            icon: _generation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.file_download_outlined),
            label: Text(_generation
                ? 'Génération en cours...'
                : 'Générer et exporter le .docx'),
          ),
        ),
      ),
    );
  }

  Widget _carteParametres() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titreCtrl,
              decoration: const InputDecoration(
                labelText: 'Titre',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _champDate(
                    'Période du',
                    _debut,
                    () => _choisirDate(estDebut: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _champDate(
                    'Période au',
                    _fin,
                    () => _choisirDate(estDebut: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Créneaux horaires (modifiables)',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  onPressed: _reinitialiserHoraires,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Réinitialiser'),
                ),
              ],
            ),
            for (var i = 0; i < EdtService.nbCreneaux; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: _horaireCtrls[i],
                  decoration: InputDecoration(
                    labelText: 'Créneau ${i + 1}',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _horaires[i] = v),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _champDate(String label, DateTime date, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        child: Row(
          children: [
            Expanded(child: Text(EdtService.formatDate(date))),
            const Icon(Icons.calendar_today, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _carteJour(int index) {
    final jour = _jours[index];
    final activites =
        jour.matieres.where((m) => m.trim().isNotEmpty).length;
    return Card(
      key: ValueKey('carte_${_cle(jour.date)}_$_revision'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        initiallyExpanded: index == 0,
        title: Text(
          '${EdtService.nomJour(jour.date)} ${EdtService.formatDate(jour.date)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text('$activites activité(s) renseignée(s)'),
        childrenPadding: const EdgeInsets.only(bottom: 12),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: index == 0 ? null : () => _copierVeille(index),
                  icon: const Icon(Icons.content_copy, size: 18),
                  label: const Text('Copier la veille'),
                ),
                TextButton.icon(
                  onPressed: () => _supprimerJour(index),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Supprimer ce jour'),
                ),
              ],
            ),
          ),
          for (var slot = 0; slot < EdtService.nbCreneaux; slot++)
            _champCreneau(index, slot),
        ],
      ),
    );
  }

  Widget _champCreneau(int jourIndex, int slot) {
    final jour = _jours[jourIndex];
    final fusion = EdtService.slotsFusionnes.contains(slot);
    final cle = '${_cle(jour.date)}_$slot';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${slot + 1}. ${_horaires[slot]}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          _champSuggestion(
            key: ValueKey('mat_${cle}_$_revision'),
            valeurInitiale: jour.matieres[slot],
            suggestions: EdtService.suggestionsActivites,
            label: 'Activité / matière',
            onChanged: (v) => jour.matieres[slot] = v,
          ),
          if (fusion)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Cellule fusionnée sur les deux lignes, comme le modèle.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else ...[
            const SizedBox(height: 6),
            _champSuggestion(
              key: ValueKey('ins_${cle}_$_revision'),
              valeurInitiale: jour.instructeurs[slot],
              suggestions: EdtService.suggestionsInstructeurs,
              label: 'Instructeur',
              onChanged: (v) => jour.instructeurs[slot] = v,
            ),
          ],
        ],
      ),
    );
  }

  Widget _champSuggestion({
    required Key key,
    required String valeurInitiale,
    required List<String> suggestions,
    required String label,
    required ValueChanged<String> onChanged,
  }) {
    return Autocomplete<String>(
      key: key,
      initialValue: TextEditingValue(text: valeurInitiale),
      optionsBuilder: (TextEditingValue valeur) {
        final q = valeur.text.trim().toLowerCase();
        if (q.isEmpty) return suggestions;
        return suggestions
            .where((s) => s.toLowerCase().contains(q))
            .toList(growable: false);
      },
      onSelected: onChanged,
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: IconButton(
              tooltip: 'Proposer des libellés',
              icon: const Icon(Icons.lightbulb_outline, size: 18),
              onPressed: () async {
                final choix = await showModalBottomSheet<String>(
                  context: context,
                  builder: (ctx) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        const ListTile(
                          dense: true,
                          title: Text(
                            'Libellés proposés',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        for (final s in suggestions)
                          ListTile(
                            dense: true,
                            title: Text(s),
                            onTap: () => Navigator.of(ctx).pop(s),
                          ),
                      ],
                    ),
                  ),
                );
                if (choix != null) {
                  controller.text = choix;
                  onChanged(choix);
                }
              },
            ),
          ),
          onChanged: onChanged,
          onSubmitted: (_) => onFieldSubmitted(),
        );
      },
    );
  }
}
