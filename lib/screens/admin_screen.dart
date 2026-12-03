import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/administration.dart';
import '../core/rbac.dart';
import '../data/personnel_repository.dart';
import '../data/utilisateur_repository.dart';
import '../models/app_user.dart';
import '../models/personnel.dart';
import '../models/referentiel.dart';
import '../providers/auth_provider.dart';
import '../providers/referentiel_provider.dart';

/// Administration des nominations : commandant d'escadron et chefs de peloton.
/// Reserve aux officiers, et plus precisement au commandant connecte.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final UtilisateurRepository _utilisateurs;
  late final PersonnelRepository _personnel;
  List<AppUser> _users = [];
  List<Personnel> _officiers = [];
  bool _loading = true;
  int _commandantsActifs = 0;

  @override
  void initState() {
    super.initState();
    final db = context.read<Database>();
    _utilisateurs = UtilisateurRepository(db);
    _personnel = PersonnelRepository(db);
    _charger();
  }

  Future<void> _charger() async {
    final users = await _utilisateurs.lister();
    final officiers = await _personnel.administrables();
    if (mounted) {
      setState(() {
        _users = users;
        _officiers = officiers;
        _loading = false;
        _commandantsActifs =
            users.where((u) => u.actif && u.estCommandantEscadron).length;
      });
    }
  }

  /// Comptes administratifs legitimes : commandant d'escadron et chefs de
  /// peloton rattaches a un officier valide. Les intrus (comptes desactives
  /// ou sans rattachement valide a un officier) sont exclus de la liste.
  List<AppUser> _administrateurs({AppUser? ignorer}) {
    final ignoreId = ignorer?.id;
    return _users.where((u) {
      if (u.actif == false) return false;
      if (ignoreId != null && u.id == ignoreId) return true;
      if (u.estCommandantEscadron) return true;
      if (u.militaireId == null) return false;
      final officier = _officierParId(u.militaireId);
      return officier != null && Administration.estAdministrateur(officier);
    }).toList();
  }

  int? _idParCode(List<RefItem> items, String code) {
    for (final e in items) {
      if (e.code == code) return e.id;
    }
    return null;
  }

  String? _libelleParId(List<RefItem> items, int? id) {
    if (id == null) return null;
    for (final e in items) {
      if (e.id == id) return e.libelle;
    }
    return null;
  }

  Personnel? _officierParId(int? id) {
    if (id == null) return null;
    for (final o in _officiers) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// Officiers nominables : on evite d'en attribuer deux au meme compte actif.
  List<Personnel> _officiersDisponibles(AppUser? ignore) {
    final utilises = <int>{
      for (final u in _users)
        if (u.actif && u.id != ignore?.id && u.militaireId != null) u.militaireId!,
    };
    return Administration.administrateurs(
      _officiers.where((o) => o.id == ignore?.militaireId || !utilises.contains(o.id)),
    );
  }

  String _fonctionDuCompte(AppUser u, ReferentielProvider ref) {
    final officier = _officierParId(u.militaireId);
    return _libelleParId(ref.fonctions, officier?.fonctionId) ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final referentiel = context.watch<ReferentielProvider>();
    if (!(auth.user?.estCommandantEscadron ?? false) ||
        !auth.peut(Perm.adminManage)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Administration')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Acces reserve au commandant d\'escadron.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    // Liste des administrateurs legitimes : commandant d'escadron et chefs de
    // peloton rattaches a un officier valide. Les intrus (comptes desactives,
    // raccroches a aucun officier reel) sont exclus de la liste.
    final administrateurs = _administrateurs();
    final commandants = administrateurs
        .where((u) => u.estCommandantEscadron)
        .toList();
    final emId = _idParCode(referentiel.sections, 'EM');
    final chefs = administrateurs
        .where((u) => !u.estCommandantEscadron)
        .where((u) => u.sectionId != null && u.sectionId != emId)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Administration - Nominations')),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_admin',
        onPressed: _ajouter,
        child: const Icon(Icons.person_add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 80),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    'Commandant : officier au grade le plus eleve. '
                    'Chefs de peloton : officiers au grade le plus eleve de chaque peloton.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Commandant d\'escadron',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                ...commandants.map((u) => _carteAdministrateur(u, referentiel)),
                if (commandants.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      'Aucun commandant actif.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Chefs de peloton',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                ...chefs.map((u) => _carteAdministrateur(u, referentiel)),
                if (chefs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      'Aucun chef de peloton actif.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
    );
  }

  /// Carte d'un compte administratif (commandant ou chef de peloton).
  Widget _carteAdministrateur(AppUser u, ReferentielProvider ref) {
    final section = _libelleParId(ref.sections, u.sectionId) ?? '';
    final fonction = _fonctionDuCompte(u, ref);
    final estDernierCommandant =
        u.estCommandantEscadron && _commandantsActifs <= 1;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        title: Text(u.nomComplet),
        subtitle: Text([
          u.username,
          u.roleLibelle,
          section,
          fonction,
          if (!u.actif) 'COMPTE DESACTIVE',
        ].where((e) => e.isNotEmpty).join(' - ')),
        onTap: () => _modifier(u),
        trailing: Switch(
          value: u.actif,
          onChanged: estDernierCommandant
              ? null
              : (v) async {
                  await _utilisateurs.basculerActif(u.id!, v);
                  await _charger();
                },
        ),
      ),
    );
  }

  Future<void> _modifier(AppUser u) async {
    final refProvider = context.read<ReferentielProvider>();
    final auth = context.read<AuthProvider>();
    final sectionsChef = refProvider.sections
        .where((s) => s.code != 'EM')
        .toList(growable: false);
    final emId = _idParCode(refProvider.sections, 'EM');
    final disponibles = _officiersDisponibles(u);
    final autreCommandantActif = _users.any(
      (x) => x.id != u.id && x.actif && x.estCommandantEscadron,
    );

    var roleCode = u.estCommandantEscadron
        ? RoleCode.cmdEscadron
        : RoleCode.chefPeloton;
    int? sectionId = u.sectionId;
    if (roleCode == RoleCode.cmdEscadron) {
      sectionId = emId;
    } else if (sectionsChef.isNotEmpty &&
        !sectionsChef.any((s) => s.id == sectionId)) {
      sectionId = sectionsChef.first.id;
    }

    var officier = _officierParId(u.militaireId);
    officier ??= Administration.officierParDefaut(
      disponibles,
      sectionId: roleCode == RoleCode.chefPeloton ? sectionId : null,
    );
    officier ??= disponibles.isEmpty ? null : disponibles.first;
    int? officierId = officier?.id;

    var ancienFonctionId = _idParCode(refProvider.fonctions, 'MILITAIRE') ??
        (refProvider.fonctions.isEmpty ? null : refProvider.fonctions.first.id);
    var ancienAutre = false;
    final ancienTexte = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Nommer - ${u.username}'),
          content: SizedBox(
            width: 460,
            child: StatefulBuilder(
              builder: (ctx, setD) {
                final ancien = _officierParId(u.militaireId);
                final aUnAncienTitulaire =
                    ancien != null && ancien.id != officierId;
                final itemsOfficier = disponibles
                    .map(
                      (o) => DropdownMenuItem<int>(
                        value: o.id,
                        child: Text([
                          Administration.libelle(o),
                          _libelleParId(refProvider.sections, o.sectionId) ?? '',
                        ].where((e) => e.isNotEmpty).join(' - ')),
                      ),
                    )
                    .toList();
                if (officierId != null &&
                    !itemsOfficier.any((e) => e.value == officierId)) {
                  officierId = itemsOfficier.isEmpty ? null : itemsOfficier.first.value;
                }

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        value: roleCode,
                        decoration: const InputDecoration(labelText: 'Fonction administrative'),
                        items: kRoleLibelles.entries
                            .map(
                              (e) => DropdownMenuItem<String>(
                                value: e.key,
                                enabled: e.key != RoleCode.cmdEscadron ||
                                    !autreCommandantActif,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setD(() {
                            roleCode = v;
                            if (v == RoleCode.cmdEscadron) {
                              sectionId = emId;
                            } else if (sectionsChef.isNotEmpty) {
                              sectionId = sectionsChef.first.id;
                            }
                            final defaut = Administration.officierParDefaut(
                              disponibles,
                              sectionId:
                                  v == RoleCode.chefPeloton ? sectionId : null,
                            );
                            officierId = defaut?.id ?? officierId;
                          });
                        },
                      ),
                      if (roleCode == RoleCode.chefPeloton)
                        DropdownButtonFormField<int>(
                          value: sectionId,
                          decoration: const InputDecoration(labelText: 'Peloton'),
                          items: sectionsChef
                              .map(
                                (s) => DropdownMenuItem<int>(
                                  value: s.id,
                                  child: Text(s.libelle),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setD(() {
                              sectionId = v;
                              final defaut = Administration.officierParDefaut(
                                disponibles,
                                sectionId: v,
                              );
                              officierId = defaut?.id ?? officierId;
                            });
                          },
                        ),
                      const SizedBox(height: 8),
                      if (itemsOfficier.isEmpty)
                        const Text(
                          'Aucun administrateur disponible pour cette nomination.',
                          style: TextStyle(color: Colors.orange),
                        )
                      else
                        DropdownButtonFormField<int>(
                          value: officierId,
                          decoration: const InputDecoration(
                            labelText: 'Militaire a nommer',
                          ),
                          items: itemsOfficier,
                          onChanged: (v) => setD(() => officierId = v),
                        ),
                      if (aUnAncienTitulaire) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Fonction de ${Administration.libelle(ancien)} apres remplacement',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                        DropdownButtonFormField<int>(
                          value: refProvider.fonctions.any(
                                  (f) => f.id == ancienFonctionId)
                              ? ancienFonctionId
                              : (refProvider.fonctions.isEmpty
                                  ? null
                                  : refProvider.fonctions.first.id),
                          decoration: const InputDecoration(labelText: 'Fonction'),
                          items: [
                            ...refProvider.fonctions.map(
                              (f) => DropdownMenuItem<int>(
                                value: f.id,
                                child: Text(f.libelle),
                              ),
                            ),
                            const DropdownMenuItem<int>(
                              value: -1,
                              child: Text('Autre (preciser)'),
                            ),
                          ],
                          onChanged: (v) => setD(() {
                            ancienFonctionId = v;
                            ancienAutre = v == -1;
                          }),
                        ),
                        if (ancienAutre)
                          TextField(
                            controller: ancienTexte,
                            decoration: const InputDecoration(
                              labelText: 'Preciser la fonction',
                            ),
                          ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: officierId == null
                  ? null
                  : () async {
                      final nomme = _officierParId(officierId);
                      if (nomme == null) return;
                      final ancien = _officierParId(u.militaireId);
                      final cibleSectionId = roleCode == RoleCode.cmdEscadron
                          ? emId
                          : sectionId;
                      final codeFonction = roleCode == RoleCode.cmdEscadron
                          ? 'CMD_UNITE'
                          : 'CMD_SECTION';
                      final fonctionId = _idParCode(
                          refProvider.fonctions, codeFonction);
                      if (fonctionId == null) return;
                      final utilisateurId = auth.user?.id;
                      final utilisateurNom = auth.user?.nomComplet;

                      if (ancien != null && ancien.id != nomme.id) {
                        int? fonctionAncien = ancienFonctionId;
                        if (ancienFonctionId == -1) {
                          final texte = ancienTexte.text.trim();
                          if (texte.isEmpty) return;
                          fonctionAncien = await refProvider
                              .ajouterReferentiel('fonctions', texte);
                        }
                        if (fonctionAncien != null && fonctionAncien > 0) {
                          await _personnel.definirFonction(
                            ancien.id!,
                            fonctionAncien,
                            sectionId: ancien.sectionId,
                            utilisateurId: utilisateurId,
                            utilisateurNom: utilisateurNom,
                          );
                        }
                      }

                      await _personnel.definirFonction(
                        nomme.id!,
                        fonctionId,
                        sectionId: cibleSectionId,
                        utilisateurId: utilisateurId,
                        utilisateurNom: utilisateurNom,
                      );
                      await _utilisateurs.modifierNomination(
                        u.id!,
                        roleCode: roleCode,
                        nomComplet: Administration.libelle(nomme),
                        militaireId: nomme.id!,
                        sectionId: cibleSectionId,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      await _charger();
                      await refProvider.charger();
                    },
              child: const Text('Enregistrer'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _ajouter() async {
    final refProvider = context.read<ReferentielProvider>();
    final auth = context.read<AuthProvider>();
    final username = TextEditingController();
    final motDePasse = TextEditingController();
    final sectionsChef = refProvider.sections
        .where((s) => s.code != 'EM')
        .toList(growable: false);
    final emId = _idParCode(refProvider.sections, 'EM');
    final disponibles = _officiersDisponibles(null);
    final commandantActif = _users.any(
      (u) => u.actif && u.estCommandantEscadron,
    );

    var roleCode = RoleCode.chefPeloton;
    var sectionId = sectionsChef.isEmpty ? null : sectionsChef.first.id;
    var officier = Administration.officierParDefaut(
      disponibles,
      sectionId: sectionId,
    );
    officier ??= disponibles.isEmpty ? null : disponibles.first;
    int? officierId = officier?.id;
    String? erreur;
    StateSetter? setEtat;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Nouveau compte officier'),
          content: SizedBox(
            width: 460,
            child: StatefulBuilder(
              builder: (ctx, setD) {
                setEtat = setD;
                final itemsOfficier = disponibles
                    .map(
                      (o) => DropdownMenuItem<int>(
                        value: o.id,
                        child: Text([
                          Administration.libelle(o),
                          _libelleParId(refProvider.sections, o.sectionId) ?? '',
                        ].where((e) => e.isNotEmpty).join(' - ')),
                      ),
                    )
                    .toList();
                if (officierId != null &&
                    !itemsOfficier.any((e) => e.value == officierId)) {
                  officierId = itemsOfficier.isEmpty ? null : itemsOfficier.first.value;
                }
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: username,
                        decoration: const InputDecoration(labelText: 'Identifiant'),
                      ),
                      TextField(
                        controller: motDePasse,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: 'Mot de passe'),
                      ),
                      DropdownButtonFormField<String>(
                        value: roleCode,
                        decoration: const InputDecoration(
                          labelText: 'Fonction administrative',
                        ),
                        items: kRoleLibelles.entries
                            .map(
                              (e) => DropdownMenuItem<String>(
                                value: e.key,
                                enabled: e.key != RoleCode.cmdEscadron ||
                                    !commandantActif,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setD(() {
                            roleCode = v;
                            if (v == RoleCode.cmdEscadron) {
                              sectionId = emId;
                            } else if (sectionsChef.isNotEmpty) {
                              sectionId = sectionsChef.first.id;
                            }
                            final defaut = Administration.officierParDefaut(
                              disponibles,
                              sectionId:
                                  v == RoleCode.chefPeloton ? sectionId : null,
                            );
                            officierId = defaut?.id ?? officierId;
                          });
                        },
                      ),
                      if (roleCode == RoleCode.chefPeloton)
                        DropdownButtonFormField<int>(
                          value: sectionId,
                          decoration: const InputDecoration(labelText: 'Peloton'),
                          items: sectionsChef
                              .map(
                                (s) => DropdownMenuItem<int>(
                                  value: s.id,
                                  child: Text(s.libelle),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setD(() {
                              sectionId = v;
                              final defaut = Administration.officierParDefaut(
                                disponibles,
                                sectionId: v,
                              );
                              officierId = defaut?.id ?? officierId;
                            });
                          },
                        ),
                      const SizedBox(height: 8),
                      if (itemsOfficier.isEmpty)
                        const Text(
                          'Aucun officier disponible.',
                          style: TextStyle(color: Colors.orange),
                        )
                      else
                        DropdownButtonFormField<int>(
                          value: officierId,
                          decoration: const InputDecoration(
                            labelText: 'Militaire a nommer',
                          ),
                          items: itemsOfficier,
                          onChanged: (v) => setD(() => officierId = v),
                        ),
                      if (erreur != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            erreur!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: officierId == null
                  ? null
                  : () async {
                      if (username.text.trim().isEmpty ||
                          motDePasse.text.isEmpty) {
                        return;
                      }
                      final nomme = _officierParId(officierId);
                      if (nomme == null) return;
                      final cibleSectionId = roleCode == RoleCode.cmdEscadron
                          ? emId
                          : sectionId;
                      final codeFonction = roleCode == RoleCode.cmdEscadron
                          ? 'CMD_UNITE'
                          : 'CMD_SECTION';
                      final fonctionId =
                          _idParCode(refProvider.fonctions, codeFonction);
                      if (fonctionId == null) return;
                      try {
                        await _personnel.definirFonction(
                          nomme.id!,
                          fonctionId,
                          sectionId: cibleSectionId,
                          utilisateurId: auth.user?.id,
                          utilisateurNom: auth.user?.nomComplet,
                        );
                        await _utilisateurs.creer(
                          username: username.text.trim(),
                          nomComplet: Administration.libelle(nomme),
                          motDePasse: motDePasse.text,
                          roleCode: roleCode,
                          militaireId: nomme.id,
                          sectionId: cibleSectionId,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _charger();
                      } catch (e) {
                        setEtat?.call(
                          () => erreur = 'Impossible de creer le compte : $e',
                        );
                      }
                    },
              child: const Text('Creer'),
            ),
          ],
        );
      },
    );
  }
}
