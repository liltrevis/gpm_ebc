/// Documents individuels pouvant etre produits depuis la fiche d'un militaire.
enum DocumentDossier {
  ficheSuivi,
  rapportMhs,
  ficheNotation,
  historiqueMedical,
  relevePunitions,
  parcoursQualifications,
  ficheIndividuelle,
}

/// Libelle du document produit.
const Map<DocumentDossier, String> kLibellesDocuments = {
  DocumentDossier.ficheSuivi: 'Fiche de suivi complète',
  DocumentDossier.rapportMhs: 'Rapport MHS',
  DocumentDossier.ficheNotation: 'Fiche de notation mensuelle',
  DocumentDossier.historiqueMedical: 'Historique médical',
  DocumentDossier.relevePunitions: 'Relevé des punitions',
  DocumentDossier.parcoursQualifications: 'Parcours et qualifications',
  DocumentDossier.ficheIndividuelle: 'Fiche individuelle de renseignements',
};

/// Courte description affichee dans le menu "Produire".
const Map<DocumentDossier, String> kDescriptionsDocuments = {
  DocumentDossier.ficheSuivi:
      'Synthèse complète : identité, parcours, punitions, notations, historique',
  DocumentDossier.rapportMhs:
      'Manière habituelle de servir : forces, faiblesses et appréciations',
  DocumentDossier.ficheNotation:
      'Notations mensuelles sur 20 et appréciations du supérieur',
  DocumentDossier.historiqueMedical:
      'Maladies, traitements et aptitudes (accès réservé)',
  DocumentDossier.relevePunitions:
      'Fiches de punition et sanctions prononcées',
  DocumentDossier.parcoursQualifications:
      'Missions, stages, qualifications et activités',
  DocumentDossier.ficheIndividuelle:
      'État civil, situation administrative, famille et contact',
};

/// Le document contient-il des donnees medicales sensibles ?
bool documentMedical(DocumentDossier document) =>
    document == DocumentDossier.historiqueMedical;

/// Format de fichier propose pour l'export d'un document produit.
enum FormatDocument { pdf, word }

const Map<FormatDocument, String> kLibellesFormats = {
  FormatDocument.pdf: 'PDF',
  FormatDocument.word: 'Word (.docx)',
};

const Map<FormatDocument, String> kDescriptionsFormats = {
  FormatDocument.pdf: 'Document prêt à imprimer ou à partager',
  FormatDocument.word: 'Document modifiable dans Microsoft Word',
};

String extensionFormat(FormatDocument format) =>
    format == FormatDocument.pdf ? 'pdf' : 'docx';
