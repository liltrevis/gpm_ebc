import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/colonnes_etat.dart';
import '../core/criteres_personnel.dart';
import '../core/etats.dart';
import '../core/format.dart';
import '../services/excel_service.dart';
import '../services/pdf_service.dart';
import '../services/word_service.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/colonnes_etat_dialog.dart';
import 'edt_form_screen.dart';
import 'etat_filtre_screen.dart';
import 'etat_liste_screen.dart';

/// Ouvre le meme parcours de creation d'etat depuis l'onglet Etats ou depuis
/// un raccourci du tableau de bord. Retourne true si un etat a ete cree.
Future<bool> ouvrirCreationEtat(BuildContext context) async {
  final choix = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Créer un état',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add),
            title: const Text('Liste'),
            subtitle:
                const Text('Sélection libre du personnel, avec nom de la liste'),
            onTap: () => Navigator.pop(ctx, 'liste'),
          ),
          ListTile(
            leading: const Icon(Icons.filter_alt),
            title: const Text('État Filtre'),
            subtitle: const Text(
                'Filtre selon les informations du personnel (MUGEFCI, habitat…)'),
            onTap: () => Navigator.pop(ctx, 'filtre'),
          ),
        ],
      ),
    ),
  );
  if (choix == null) return false;
  if (choix == 'filtre') {
    final cree = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EtatFiltreScreen()),
    );
    return cree ?? false;
  }
  final cree = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => const EtatListeScreen(mode: ModeEtat.liste)),
  );
  return cree ?? false;
}

/// Onglet "Etats" : creation, consultation et exports (PDF / Excel).
class EtatsScreen extends StatefulWidget {
  const EtatsScreen({super.key});

  @override
  State<EtatsScreen> createState() => _EtatsScreenState();
}

class _EtatsScreenState extends State<EtatsScreen> {
  List<Map<String, Object?>> _historique = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _charger());
  }

  Future<void> _charger() async {
    final dash = context.read<DashboardProvider>();
    if (dash.stats.effectifTotal == 0 && !dash.loading) {
      await dash.charger();
    }
    final h = await dash.historique();
    if (mounted) setState(() => _historique = h);
  }

  Future<void> _creerEtat() async {
    if (await ouvrirCreationEtat(context)) await _charger();
  }

  /// Bouton « + » de l'onglet Etats : liste deroulante des creations.
  Widget _boutonCreer() {
    return PopupMenuButton<String>(
      tooltip: 'Créer',
      offset: const Offset(0, -220),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: const FloatingActionButton(
        onPressed: null,
        child: Icon(Icons.add),
      ),
      onSelected: (value) {
        if (value == 'etat') {
          _creerEtat();
        } else if (value == 'mission') {
          _missionActivites();
        } else if (value == 'edt') {
          _etablirEdt();
        } else if (value == 'spa') {
          _exporterSpa();
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem<String>(
          value: 'etat',
          child: ListTile(
            leading: Icon(Icons.description_outlined),
            title: Text('État'),
            subtitle: Text('Liste ou état filtré'),
          ),
        ),
        PopupMenuItem<String>(
          value: 'spa',
          child: ListTile(
            leading: Icon(Icons.person_off_outlined),
            title: Text('SPA'),
            subtitle: Text('Situation des personnels absents'),
          ),
        ),
        PopupMenuItem<String>(
          value: 'mission',
          child: ListTile(
            leading: Icon(Icons.swap_horiz),
            title: Text('Mission / activités'),
            subtitle: Text('Changement de position'),
          ),
        ),
        PopupMenuItem<String>(
          value: 'edt',
          child: ListTile(
            leading: Icon(Icons.schedule),
            title: Text('Établir EDT'),
            subtitle: Text('Formulaire + génération fichier'),
          ),
        ),
      ],
    );
  }

  /// Mission / activites : utilise le parcours « changement de position ».
  Future<void> _missionActivites() async {
    final cree = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const EtatListeScreen(mode: ModeEtat.position),
      ),
    );
    if (cree == true) await _charger();
  }

  /// Établir un emploi du temps : ouvre le formulaire complet.
  Future<void> _etablirEdt() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EdtFormScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: auth.peut('rapport.create') ? _boutonCreer() : null,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 12),
          Text(
            'Historique activités',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_historique.isEmpty)
            const Card(child: ListTile(title: Text('Aucun etat historise.')))
          else
            ..._historique.map((h) =>
                _carteEtat(h, auth.peut('rapport.export'), auth.peut('rapport.create'))),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _exporterSpa() async {
    final choix = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Exporter la SPA',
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
    try {
      final data = await context.read<DashboardProvider>().spa();
      switch (choix) {
        case 'pdf':
          final bytes = await PdfService.spa(data);
          await PdfService.partager(bytes, 'spa_${aujourdHui()}.pdf');
          break;
        case 'excel':
          final path = await ExcelService.spa(data);
          if (mounted) _snack('Export Excel: $path');
          break;
        case 'word':
          final path = await WordService.spa(data);
          if (mounted) _snack('Export Word: $path');
          break;
      }
    } catch (e) {
      if (mounted) _snack('Export impossible: $e');
    }
  }

  Widget _carteEtat(Map<String, Object?> h, bool peutExport, bool peutGerer) {
    final nom = _nomListe(h);
    final concernes = _concernes(h);
    final code = (h['type'] as String?)?.toUpperCase();
    final type = etatTypeLibelle(h['type'] as String?);
    final duree = _dureeEtat(h);
    final resume = code == kTypeFiltre ? _resumeFiltre(h) : null;
    final infos = '$type - ${afficherDateFr(h['date'] as String?)} - '
        '${concernes.length} personne(s)';
    final complement = resume ?? 'Durée : ${duree ?? "indéterminée"}';
    return Card(
      child: ListTile(
        leading: Icon(_iconeEtat(code)),
        title: Text(nom ?? 'Etat $type'),
        isThreeLine: true,
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(infos),
            Text(complement, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        onTap: concernes.isEmpty ? null : () => _voirListe(h, concernes),
        trailing: PopupMenuButton<String>(
          tooltip: 'Exporter',
          onSelected: (v) {
            if (v == 'voir') {
              _voirListe(h, concernes);
            } else if (v == 'exporter') {
              _exporterEtat(h);
            } else if (v == 'supprimer') {
              _supprimerEtat(h);
            }
          },
          itemBuilder: (ctx) => [
            if (concernes.isNotEmpty)
              const PopupMenuItem(value: 'voir', child: Text('Voir la liste')),
            if (peutExport)
              const PopupMenuItem(
                  value: 'exporter',
                  child: ListTile(
                      dense: true,
                      leading: Icon(Icons.file_download),
                      title: Text('Exporter'))),
            if (peutGerer)
              const PopupMenuItem(
                  value: 'supprimer',
                  child: ListTile(
                      dense: true,
                      leading: Icon(Icons.delete_outline),
                      title: Text('Supprimer'))),
          ],
        ),
      ),
    );
  }

  IconData _iconeEtat(String? code) {
    switch (code) {
      case kTypeListe:
        return Icons.checklist;
      case kTypeFiltre:
        return Icons.filter_alt;
      default:
        return Icons.playlist_add_check;
    }
  }

  /// Resume des criteres d'un etat de type FILTRE, ou null si absent.
  String? _resumeFiltre(Map<String, Object?> h) {
    final data = _contenu(h)?['filtre'];
    if (data is! Map) return null;
    final filtre = FiltrePersonnel.fromJson(data.cast<String, Object?>());
    if (filtre == null || filtre.criteres.isEmpty) return null;
    return 'Critères : ${resumeFiltre(filtre)}';
  }

  String? _dureeEtat(Map<String, Object?> h) {
    final duree = _contenu(h)?['duree'];
    return (duree is String && duree.trim().isNotEmpty) ? duree.trim() : null;
  }

  String? _nomListe(Map<String, Object?> h) {
    final data = _contenu(h);
    final nom = data?['nom'];
    return (nom is String && nom.trim().isNotEmpty) ? nom : null;
  }

  List<Map<String, Object?>> _concernes(Map<String, Object?> h) {
    final data = _contenu(h);
    final liste = data?['concernes'];
    if (liste is List) {
      return liste
          .whereType<Map>()
          .map((e) => e.cast<String, Object?>())
          .toList();
    }
    return const [];
  }

  Map<String, Object?>? _contenu(Map<String, Object?> h) {
    final raw = h['contenu_json'];
    if (raw is! String || raw.isEmpty) return null;
    try {
      final data = jsonDecode(raw);
      if (data is Map) return data.cast<String, Object?>();
    } catch (_) {}
    return null;
  }

  Future<void> _voirListe(
      Map<String, Object?> h, List<Map<String, Object?>> concernes) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_nomListe(h) ?? 'Etat ${etatTypeLibelle(h['type'] as String?)}'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (var i = 0; i < concernes.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${i + 1}. ${concernes[i]['nom'] ?? ''}'
                    '${_detail(concernes[i]).isEmpty ? '' : ' (${_detail(concernes[i])})'}',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fermer')),
        ],
      ),
    );
  }

  String _detail(Map<String, Object?> c) => positionTexte(c);

  String _titreEtat(Map<String, Object?> h) =>
      _nomListe(h) ?? 'Etat ${etatTypeLibelle(h['type'] as String?)}';

  Future<void> _exporterEtat(Map<String, Object?> h) async {
    final concernes = _concernes(h);
    if (concernes.isEmpty) {
      _snack('Aucune donnee a exporter.');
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
    final colonnes = await choisirColonnesEtat(context);
    if (colonnes == null) return;
    final titre = _titreEtat(h);
    final duree = _dureeEtat(h);
    final sousTitre =
        '${etatTypeLibelle(h['type'] as String?)} - ${afficherDateFr(h['date'] as String?)}'
        '${duree == null ? '' : ' - Durée $duree'}';
    try {
      switch (choix) {
        case 'pdf':
          final bytes = await PdfService.etatListe(
            titre,
            sousTitre: sousTitre,
            concernes: concernes,
            colonnes: colonnes,
          );
          await PdfService.partager(bytes, '${_slug(titre)}.pdf');
          break;
        case 'excel':
          final path = await ExcelService.etatListe(
            titre,
            concernes: concernes,
            colonnes: colonnes,
            nomFichier: _slug(titre),
          );
          if (mounted) _snack('Export Excel: $path');
          break;
        case 'word':
          final path = await WordService.etat(
            titre,
            sousTitre: sousTitre,
            concernes: concernes,
            colonnes: colonnes,
            nomFichier: _slug(titre),
          );
          if (mounted) _snack('Export Word: $path');
          break;
      }
    } catch (e) {
      if (mounted) _snack('Export impossible: $e');
    }
  }
  Future<void> _supprimerEtat(Map<String, Object?> h) async {
    final id = h['id'] as int?;
    if (id == null) return;
    final nom = _titreEtat(h);
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer l\'etat'),
        content: Text('Supprimer definitivement l\'etat "$nom" ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirme != true) return;
    final auth = context.read<AuthProvider>();
    await context.read<DashboardProvider>().supprimerEtat(
          id,
          utilisateurId: auth.user?.id,
          utilisateurNom: auth.user?.nomComplet,
        );
    if (!mounted) return;
    await _charger();
    _snack('Etat supprime.');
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
}
