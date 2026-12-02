import '../models/personnel.dart';
import 'champs_personnel.dart';

/// Operateurs disponibles pour construire un etat a la demande.
enum OperateurCritere {
  estVide,
  nEstPasVide,
  egal,
  different,
  contient,
  neContientPas,
  commencePar,
  superieur,
  inferieur,
}

/// Mode de combinaison des conditions d'un filtre.
enum ConjonctionCritere { et, ou }

const Map<OperateurCritere, String> kOperateursCritere = {
  OperateurCritere.estVide: 'est vide',
  OperateurCritere.nEstPasVide: "n'est pas vide",
  OperateurCritere.egal: 'est egal a',
  OperateurCritere.different: 'est different de',
  OperateurCritere.contient: 'contient',
  OperateurCritere.neContientPas: 'ne contient pas',
  OperateurCritere.commencePar: 'commence par',
  OperateurCritere.superieur: 'est superieur a',
  OperateurCritere.inferieur: 'est inferieur a',
};

const Map<ConjonctionCritere, String> kConjonctionsCritere = {
  ConjonctionCritere.et: 'ET',
  ConjonctionCritere.ou: 'OU',
};

/// Une condition unitaire portant sur une information du personnel.
class CriterePersonnel {
  final ChampPersonnel champ;
  final OperateurCritere operateur;
  final String valeur;

  const CriterePersonnel({
    required this.champ,
    required this.operateur,
    this.valeur = '',
  });

  bool evalue(Personnel p) => _evaluerCritere(this, p);

  String get resume => resumeCritere(this);

  Map<String, Object?> toJson() => {
        'champ': champ.libelle,
        'operateur': operateur.name,
        'valeur': valeur,
      };

  static CriterePersonnel? fromJson(Map<String, Object?> json) {
    final champ = champParLibelle(json['champ']?.toString() ?? '');
    if (champ == null) return null;
    final nomOperateur = json['operateur']?.toString() ?? '';
    final operateur = OperateurCritere.values.firstWhere(
      (e) => e.name == nomOperateur,
      orElse: () => OperateurCritere.egal,
    );
    return CriterePersonnel(
      champ: champ,
      operateur: operateur,
      valeur: json['valeur']?.toString() ?? '',
    );
  }
}

/// Un filtre compose de plusieurs conditions, combinees avec ET ou OU.
class FiltrePersonnel {
  final ConjonctionCritere conjonction;
  final List<CriterePersonnel> criteres;

  const FiltrePersonnel({
    this.conjonction = ConjonctionCritere.et,
    this.criteres = const [],
  });

  bool evalue(Personnel p) {
    if (criteres.isEmpty) return true;
    if (conjonction == ConjonctionCritere.et) {
      return criteres.every((c) => c.evalue(p));
    }
    return criteres.any((c) => c.evalue(p));
  }

  List<Personnel> appliquer(Iterable<Personnel> personnes) =>
      personnes.where(evalue).toList();

  String get resume => resumeFiltre(this);

  Map<String, Object?> toJson() => {
        'conjonction': conjonction.name,
        'criteres': criteres.map((c) => c.toJson()).toList(),
        'resume': resume,
      };

  static FiltrePersonnel? fromJson(Map<String, Object?> json) {
    final rawCriteres = json['criteres'];
    if (rawCriteres is! List) return null;
    final criteres = <CriterePersonnel>[];
    for (final raw in rawCriteres) {
      if (raw is! Map) continue;
      final critere = CriterePersonnel.fromJson(raw.cast<String, Object?>());
      if (critere != null) criteres.add(critere);
    }
    final nomConjonction = json['conjonction']?.toString() ?? '';
    final conjonction = ConjonctionCritere.values.firstWhere(
      (e) => e.name == nomConjonction,
      orElse: () => ConjonctionCritere.et,
    );
    return FiltrePersonnel(conjonction: conjonction, criteres: criteres);
  }
}

/// Champ correspondant a un libelle de [kChampsPersonnel].
ChampPersonnel? champParLibelle(String libelle) {
  for (final champ in kChampsPersonnel) {
    if (champ.libelle == libelle) return champ;
  }
  return null;
}

/// Operateurs pertinents pour un champ donne.
List<OperateurCritere> operateursPourChamp(ChampPersonnel champ) {
  switch (champ.type) {
    case TypeChamp.texte:
    case TypeChamp.position:
      return const [
        OperateurCritere.estVide,
        OperateurCritere.nEstPasVide,
        OperateurCritere.egal,
        OperateurCritere.different,
        OperateurCritere.contient,
        OperateurCritere.neContientPas,
        OperateurCritere.commencePar,
      ];
    case TypeChamp.date:
    case TypeChamp.entier:
    case TypeChamp.nombre:
      return const [
        OperateurCritere.estVide,
        OperateurCritere.nEstPasVide,
        OperateurCritere.egal,
        OperateurCritere.different,
        OperateurCritere.superieur,
        OperateurCritere.inferieur,
      ];
    case TypeChamp.referentiel:
    case TypeChamp.section:
    case TypeChamp.fonction:
      return const [
        OperateurCritere.estVide,
        OperateurCritere.nEstPasVide,
        OperateurCritere.egal,
        OperateurCritere.different,
      ];
  }
}

/// Vrai si l'operateur ne demande pas de valeur.
bool operateurSansValeur(OperateurCritere operateur) =>
    operateur == OperateurCritere.estVide ||
    operateur == OperateurCritere.nEstPasVide;

/// Valeur affichable d'un champ pour un militaire.
String valeurChamp(Personnel p, ChampPersonnel champ) {
  switch (champ.libelle) {
    case 'GRADE':
      return p.gradeLibelle ?? p.gradeCode ?? '';
    case 'NOM ET PRENOMS':
      return p.nomPrenoms;
    case 'MATRICULE':
      return p.matricule ?? '';
    case 'MECANO':
      return p.mecano ?? '';
    case 'ESCADRON':
      return p.escadronLibelle ?? p.escadronCode ?? '';
    case 'PELOTON':
      return p.sectionLibelle ?? '';
    case 'FONCTION':
      return p.fonctionLibelle ?? '';
    case 'POSITION':
      return p.position ?? '';
    case 'CATEGORIE':
      return p.categorieLibelle ?? '';
    case 'GENRE':
      return p.genre ?? '';
    case 'SITUATION MATRIMONIALE':
      return p.situationMatrimonialeLibelle ?? '';
    case 'DOMAINE':
      return p.domaineLibelle ?? '';
    case 'GROUPE SANGUIN':
      return p.groupeSanguinCode ?? '';
    case 'TAILLE':
      return p.taille?.toString() ?? '';
    case "NBRE D'ENFANT":
      return p.nombreEnfants?.toString() ?? '';
  }
  final colonne = champ.colonne;
  if (colonne == null) return '';
  return (p.toMap()[colonne] ?? '').toString();
}

/// Resume lisible d'un critere.
String resumeCritere(CriterePersonnel critere) {
  final operateur =
      kOperateursCritere[critere.operateur] ?? critere.operateur.name;
  if (operateurSansValeur(critere.operateur)) {
    return '${critere.champ.libelle} $operateur';
  }
  return '${critere.champ.libelle} $operateur "${critere.valeur}"';
}

/// Resume lisible d'un filtre complet.
String resumeFiltre(FiltrePersonnel filtre) {
  if (filtre.criteres.isEmpty) return 'Aucun critere';
  final lien = kConjonctionsCritere[filtre.conjonction] ?? 'ET';
  return filtre.criteres.map(resumeCritere).join(' $lien ');
}

bool _evaluerCritere(CriterePersonnel critere, Personnel p) {
  final brut = valeurChamp(p, critere.champ).trim();
  final attendu = critere.valeur.trim();
  switch (critere.operateur) {
    case OperateurCritere.estVide:
      return brut.isEmpty;
    case OperateurCritere.nEstPasVide:
      return brut.isNotEmpty;
    case OperateurCritere.egal:
      return _egaux(critere.champ, brut, attendu);
    case OperateurCritere.different:
      return !_egaux(critere.champ, brut, attendu);
    case OperateurCritere.contient:
      return _normaliser(brut).contains(_normaliser(attendu));
    case OperateurCritere.neContientPas:
      return !_normaliser(brut).contains(_normaliser(attendu));
    case OperateurCritere.commencePar:
      return _normaliser(brut).startsWith(_normaliser(attendu));
    case OperateurCritere.superieur:
      return _comparer(critere.champ, brut, attendu) > 0;
    case OperateurCritere.inferieur:
      return _comparer(critere.champ, brut, attendu) < 0;
  }
}

bool _egaux(ChampPersonnel champ, String a, String b) {
  if (champ.type == TypeChamp.entier || champ.type == TypeChamp.nombre) {
    final da = _nombre(a);
    final db = _nombre(b);
    if (da != null && db != null) return da == db;
  }
  return _normaliser(a) == _normaliser(b);
}

int _comparer(ChampPersonnel champ, String a, String b) {
  if (champ.type == TypeChamp.entier || champ.type == TypeChamp.nombre) {
    final da = _nombre(a);
    final db = _nombre(b);
    if (da != null && db != null) return da.compareTo(db);
  }
  return _normaliser(a).compareTo(_normaliser(b));
}

double? _nombre(String valeur) =>
    double.tryParse(valeur.trim().replaceAll(',', '.'));

String _normaliser(String valeur) {
  const accents = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ä': 'a',
    'ã': 'a',
    'å': 'a',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'ö': 'o',
    'õ': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
  };
  var texte = valeur.trim().toLowerCase();
  accents.forEach((accent, sansAccent) {
    texte = texte.replaceAll(accent, sansAccent);
  });
  return texte.replaceAll(RegExp(r'\s+'), ' ');
}

/// Regroupement des informations du personnel pour le menu de choix.
class RubriqueChampsPersonnel {
  final String libelle;
  final List<ChampPersonnel> champs;

  const RubriqueChampsPersonnel(this.libelle, this.champs);
}

List<ChampPersonnel> _champs(List<String> libelles) {
  final resultat = <ChampPersonnel>[];
  for (final libelle in libelles) {
    final champ = champParLibelle(libelle);
    if (champ != null) resultat.add(champ);
  }
  return resultat;
}

final List<RubriqueChampsPersonnel> kRubriquesChampsPersonnel = [
  RubriqueChampsPersonnel('Identite', _champs([
    'GRADE',
    'NOM ET PRENOMS',
    'MATRICULE',
    'MECANO',
    'CATEGORIE',
    'GENRE',
    'DATE DE NAISSANCE',
    'LIEU DE NAISSANCE',
    'NOM DU PERE',
    'NOM DE LA MERE',
    'GROUPE SANGUIN',
    'TAILLE',
  ])),
  RubriqueChampsPersonnel('Situation familiale', _champs([
    'SITUATION MATRIMONIALE',
    'NOM CONJOINT',
    "NBRE D'ENFANT",
  ])),
  RubriqueChampsPersonnel('Affectation et carriere', _champs([
    'ESCADRON',
    'PELOTON',
    'FONCTION',
    'POSITION',
    'DATE DEBUT SERVICE',
    'DATE DE NOMINATION',
    'REFERENCE DE NOMINATION',
    "DATE D'ARRIVEE AU CORPS",
    "DATE D'EFFET",
    'UNITE DE PROVENANCE',
    "REFERENCE D'AFFECTATION",
    "DATE D'AFFECTATION / RADIATION OU DECES",
    "NOUVELLE UNITE D'AFFECTATION / LIEU DE DECES",
    'REFERENCE',
    'DOMAINE',
    'DIPLOME MILITAIRE',
    'DECISION',
    'DIPLOME CIVIL',
    "NIVEAU D'ETUDE",
    'PROMOTION OU CLASSE',
  ])),
  RubriqueChampsPersonnel('Documents administratifs', _champs([
    'N° CIM',
    'CNI',
    'NNI',
    'PASSEPORT',
    'MUGEFCI',
    'FPM',
    'CMU',
    'LIVRET MATRICULE',
    'DOSSIER DE PENSION',
    'DROIT A DOSSIER DE PENSION',
    'SITUATION DOSSIER',
  ])),
  RubriqueChampsPersonnel('Contact et habitat', _champs([
    "PERSONNE A APPELER EN CAS D'URGENCE",
    'N° TELEPHONE',
    "LIEU D'HABITATION",
  ])),
];
