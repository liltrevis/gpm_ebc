/// Entrees du dossier de suivi du personnel : parcours (missions, stages,
/// qualifications, activites), punitions, dossier medical et notations
/// mensuelles.
library;

import 'dart:convert';

/// Type d'entree du parcours professionnel.
enum TypeParcours { mission, stage, qualification, activite }

const Map<TypeParcours, String> kTypesParcours = {
  TypeParcours.mission: 'Mission',
  TypeParcours.stage: 'Stage',
  TypeParcours.qualification: 'Qualification',
  TypeParcours.activite: 'Activité',
};

TypeParcours typeParcoursDepuis(String? code) {
  final c = (code ?? '').trim().toUpperCase();
  for (final t in TypeParcours.values) {
    if (t.name.toUpperCase() == c) return t;
  }
  return TypeParcours.mission;
}

String codeTypeParcours(TypeParcours type) => type.name.toUpperCase();

/// Aptitudes medicales proposees.
const List<String> kAptitudesMedicales = ['Apte', 'Apte avec restrictions', 'Inapte temporaire', 'Inapte'];

/// Une mission, un stage, une qualification ou une activite du parcours.
class DossierParcours {
  int? id;
  int militaireId;
  String? date;
  /// Fin explicite de la periode (mission, stage, activite...).
  String? dateFin;
  TypeParcours type;
  String libelle;
  String? certificat;
  String? lieu;
  String? duree;
  String? observation;

  DossierParcours({
    this.id,
    required this.militaireId,
    this.date,
    this.dateFin,
    this.type = TypeParcours.mission,
    required this.libelle,
    this.certificat,
    this.lieu,
    this.duree,
    this.observation,
  });

  factory DossierParcours.fromMap(Map<String, Object?> m) => DossierParcours(
        id: m['id'] as int?,
        militaireId: (m['militaire_id'] as int?) ?? 0,
        date: m['date'] as String?,
        dateFin: m['date_fin'] as String?,
        type: typeParcoursDepuis(m['type'] as String?),
        libelle: (m['libelle'] ?? '') as String,
        certificat: m['certificat'] as String?,
        lieu: m['lieu'] as String?,
        duree: m['duree'] as String?,
        observation: m['observation'] as String?,
      );

  Map<String, Object?> toMap({bool avecId = false}) => {
        if (avecId && id != null) 'id': id,
        'militaire_id': militaireId,
        'date': date,
        'date_fin': dateFin,
        'type': codeTypeParcours(type),
        'libelle': libelle,
        'certificat': certificat,
        'lieu': lieu,
        'duree': duree,
        'observation': observation,
      };
}

/// Une punition (fiche structuree).
class DossierPunition {
  int? id;
  int militaireId;
  String? date;
  String? motif;
  String? sanction;
  String? duree;
  String? autorite;
  String? reference;
  String? observation;

  DossierPunition({
    this.id,
    required this.militaireId,
    this.date,
    this.motif,
    this.sanction,
    this.duree,
    this.autorite,
    this.reference,
    this.observation,
  });

  factory DossierPunition.fromMap(Map<String, Object?> m) => DossierPunition(
        id: m['id'] as int?,
        militaireId: (m['militaire_id'] as int?) ?? 0,
        date: m['date'] as String?,
        motif: m['motif'] as String?,
        sanction: m['sanction'] as String?,
        duree: m['duree'] as String?,
        autorite: m['autorite'] as String?,
        reference: m['reference'] as String?,
        observation: m['observation'] as String?,
      );

  Map<String, Object?> toMap({bool avecId = false}) => {
        if (avecId && id != null) 'id': id,
        'militaire_id': militaireId,
        'date': date,
        'motif': motif,
        'sanction': sanction,
        'duree': duree,
        'autorite': autorite,
        'reference': reference,
        'observation': observation,
      };
}

/// Une entree du dossier medical (donnees sensibles).
class DossierMedical {
  int? id;
  int militaireId;
  String? date;
  String? maladie;
  String? traitement;
  String? infos;
  String? aptitude;
  String? medecin;

  DossierMedical({
    this.id,
    required this.militaireId,
    this.date,
    this.maladie,
    this.traitement,
    this.infos,
    this.aptitude,
    this.medecin,
  });

  factory DossierMedical.fromMap(Map<String, Object?> m) => DossierMedical(
        id: m['id'] as int?,
        militaireId: (m['militaire_id'] as int?) ?? 0,
        date: m['date'] as String?,
        maladie: m['maladie'] as String?,
        traitement: m['traitement'] as String?,
        infos: m['infos'] as String?,
        aptitude: m['aptitude'] as String?,
        medecin: m['medecin'] as String?,
      );

  Map<String, Object?> toMap({bool avecId = false}) => {
        if (avecId && id != null) 'id': id,
        'militaire_id': militaireId,
        'date': date,
        'maladie': maladie,
        'traitement': traitement,
        'infos': infos,
        'aptitude': aptitude,
        'medecin': medecin,
      };
}

/// Appreciation mensuelle (notation /20) et maniere habituelle de servir.
class DossierNotation {
  int? id;
  int militaireId;

  /// Periode au format `AAAA-MM`.
  String? periode;
  double? note;
  String? appreciation;

  /// Forces (points forts) de la maniere habituelle de servir.
  String? forces;

  /// Faiblesses (points a ameliorer) de la maniere habituelle de servir.
  String? faiblesses;
  String? evaluateur;
  String? date;

  DossierNotation({
    this.id,
    required this.militaireId,
    this.periode,
    this.note,
    this.appreciation,
    this.forces,
    this.faiblesses,
    this.evaluateur,
    this.date,
  });

  factory DossierNotation.fromMap(Map<String, Object?> m) => DossierNotation(
        id: m['id'] as int?,
        militaireId: (m['militaire_id'] as int?) ?? 0,
        periode: m['periode'] as String?,
        note: (m['note'] as num?)?.toDouble(),
        appreciation: m['appreciation'] as String?,
        forces: m['forces'] as String?,
        faiblesses: m['faiblesses'] as String?,
        evaluateur: m['evaluateur'] as String?,
        date: m['date'] as String?,
      );

  Map<String, Object?> toMap({bool avecId = false}) => {
        if (avecId && id != null) 'id': id,
        'militaire_id': militaireId,
        'periode': periode,
        'note': note,
        'appreciation': appreciation,
        'forces': forces,
        'faiblesses': faiblesses,
        'evaluateur': evaluateur,
        'date': date,
      };
}

/// Dotation individuelle : arme individuelle et tenues possedees.
class DossierDotation {
  int? id;
  int militaireId;

  /// Numero de l'arme individuelle affectee.
  String? armeIndividuelle;

  /// Liste des tenues possedees.
  List<String> tenues;

  DossierDotation({
    this.id,
    required this.militaireId,
    this.armeIndividuelle,
    List<String>? tenues,
  }) : tenues = List<String>.from(tenues ?? const []);

  factory DossierDotation.fromMap(Map<String, Object?> m) => DossierDotation(
        id: m['id'] as int?,
        militaireId: (m['militaire_id'] as int?) ?? 0,
        armeIndividuelle: m['arme_individuelle'] as String?,
        tenues: _tenuesDepuis(m['tenues'] as String?),
      );

  Map<String, Object?> toMap({bool avecId = false}) => {
        if (avecId && id != null) 'id': id,
        'militaire_id': militaireId,
        'arme_individuelle': armeIndividuelle,
        'tenues': jsonEncode(tenues),
      };

  bool get estVide =>
      (armeIndividuelle ?? '').trim().isEmpty && tenues.isEmpty;
}

List<String> _tenuesDepuis(String? valeur) {
  final texte = (valeur ?? '').trim();
  if (texte.isEmpty) return const [];
  try {
    final decode = jsonDecode(texte);
    if (decode is List) {
      return decode
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
  } catch (_) {
    // Ancienne valeur eventuelle : une tenue par ligne.
  }
  return texte
      .split(RegExp(r'\r?\n'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
}

/// Categorie d'un evenement de l'historique personnel.
enum CategorieEvenement { parcours, punition, medical, permission, notation }
const Map<CategorieEvenement, String> kCategoriesEvenement = {
  CategorieEvenement.parcours: 'Parcours',
  CategorieEvenement.punition: 'Punition',
  CategorieEvenement.medical: 'Médical',
  CategorieEvenement.permission: 'Permission',
  CategorieEvenement.notation: 'Notation',
};

/// Evenement agrege pour l'historique personnel (frise chronologique).
class EvenementDossier {
  final String? date;
  final CategorieEvenement categorie;
  final String titre;
  final String? detail;

  const EvenementDossier({
    this.date,
    required this.categorie,
    required this.titre,
    this.detail,
  });
}

const List<String> _moisFr = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet',
  'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

/// Libelle lisible d'une periode `AAAA-MM` (ex : « mars 2026 »).
String libellePeriode(String? periode) {
  final p = (periode ?? '').trim();
  final parties = p.split('-');
  if (parties.length < 2) return p;
  final annee = int.tryParse(parties[0]);
  final mois = int.tryParse(parties[1]);
  if (annee == null || mois == null || mois < 1 || mois > 12) return p;
  return '${_moisFr[mois - 1]} $annee';
}

/// Note formatee « 14 / 20 » (ou vide si absente).
String noteSur20(double? note) {
  if (note == null) return '';
  final entier = note == note.roundToDouble();
  return '${note.toStringAsFixed(entier ? 0 : 1)} / 20';
}

String? _texteOuNull(String? valeur) {
  final v = (valeur ?? '').trim();
  return v.isEmpty ? null : v;
}

String? _joindre(Iterable<String?> valeurs, [String separateur = ' · ']) {
  final parts = valeurs.map(_texteOuNull).whereType<String>().toList();
  return parts.isEmpty ? null : parts.join(separateur);
}

String _cleDate(String? date) => (date ?? '').trim();

/// Fusionne les entrees du dossier et les situations (permissions, maladies)
/// en un historique unique, du plus recent au plus ancien.
List<EvenementDossier> fusionnerHistorique({
  List<DossierParcours> parcours = const [],
  List<DossierPunition> punitions = const [],
  List<DossierMedical> medical = const [],
  List<DossierNotation> notations = const [],
  List<EvenementDossier> situations = const [],
}) {
  final evenements = <EvenementDossier>[
    for (final e in parcours)
      EvenementDossier(
        date: e.date,
        categorie: CategorieEvenement.parcours,
        titre: '${kTypesParcours[e.type] ?? 'Parcours'} : ${e.libelle}',
        detail: _joindre([
          e.certificat == null ? null : 'Certificat : ${e.certificat}',
          e.lieu,
          e.duree,
          e.observation,
        ]),
      ),
    for (final e in punitions)
      EvenementDossier(
        date: e.date,
        categorie: CategorieEvenement.punition,
        titre: e.motif == null || e.motif!.trim().isEmpty
            ? 'Punition'
            : 'Punition : ${e.motif}',
        detail: _joindre([
          e.sanction,
          e.duree,
          e.autorite,
          e.reference,
          e.observation,
        ]),
      ),
    for (final e in medical)
      EvenementDossier(
        date: e.date,
        categorie: CategorieEvenement.medical,
        titre: e.maladie == null || e.maladie!.trim().isEmpty
            ? 'Consultation médicale'
            : 'Maladie : ${e.maladie}',
        detail: _joindre([
          e.traitement == null ? null : 'Traitement : ${e.traitement}',
          e.aptitude,
          e.medecin,
          e.infos,
        ]),
      ),
    for (final e in notations)
      EvenementDossier(
        date: e.date ?? e.periode,
        categorie: CategorieEvenement.notation,
        titre: 'Notation ${libellePeriode(e.periode)}',
        detail: _joindre([
          noteSur20(e.note),
          e.appreciation,
        ]),
      ),
    ...situations,
  ];
  evenements.sort((a, b) => _cleDate(b.date).compareTo(_cleDate(a.date)));
  return evenements;
}
