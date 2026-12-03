/// Calcul et formatage des échéances (délais) utilisés par les rappels.
///
/// Les délais de l'application sont saisis sous forme de date de début et de
/// durée libre (« 48h », « 3 jours », « 2 semaines », « 1 mois »...). Ce fichier
/// convertit ces informations en une date d'échéance exploitable.
library;

/// Ne conserve que la partie date (année, mois, jour).
DateTime dateSeule(DateTime date) =>
    DateTime(date.year, date.month, date.day);

/// Parse une date ISO (`2026-01-19`, `2026-01-19T10:30:00`) ou française
/// (`19/01/2026`). Retourne null si la valeur est vide ou invalide.
DateTime? parserDate(String? valeur) {
  final texte = (valeur ?? '').trim();
  if (texte.isEmpty) return null;
  final iso = DateTime.tryParse(texte);
  if (iso != null) return iso.isUtc ? iso.toLocal() : iso;
  final francais = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})')
      .firstMatch(texte);
  if (francais == null) return null;
  final jour = int.tryParse(francais.group(1)!);
  final mois = int.tryParse(francais.group(2)!);
  final annee = int.tryParse(francais.group(3)!);
  if (jour == null || mois == null || annee == null) return null;
  return DateTime(annee, mois, jour);
}

/// Ajoute [mois] mois à [date] en respectant la fin de mois (31 janvier +
/// 1 mois = 28/29 février). Les fractions de mois sont converties en jours.
DateTime _ajouterMois(DateTime date, double mois) {
  final entiers = mois.floor();
  final reste = mois - entiers;
  final totalMois = date.month - 1 + entiers;
  final annee = date.year + (totalMois ~/ 12);
  final moisCible = totalMois % 12 + 1;
  final dernierJour = DateTime(annee, moisCible + 1, 0).day;
  final jour = date.day > dernierJour ? dernierJour : date.day;
  var resultat =
      DateTime(annee, moisCible, jour, date.hour, date.minute, date.second);
  if (reste > 0) {
    resultat = resultat.add(Duration(days: (reste * 30).round()));
  }
  return resultat;
}

/// Interprète une durée libre et l'ajoute à [debut].
///
/// Formats reconnus : minutes (`mn`), heures (`h`), jours (`j`, `jours`),
/// semaines (`sem`), mois et années. Un nombre seul est interprété en jours.
/// Retourne null si rien n'est exploitable.
DateTime? ajouterDuree(DateTime debut, String? duree) {
  final texte = (duree ?? '').trim().toLowerCase();
  if (texte.isEmpty) return null;

  final regex = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*'
    r'(minutes?|mins?|mn|heure?s?|hrs?|h|jours?|journ[ée]es?|jrs?|jr|j|'
    r'semaines?|sem|mois|ann[ée]es?|ann[ée]e|ans?|an)',
  );

  var resultat = debut;
  var trouve = false;
  for (final correspondance in regex.allMatches(texte)) {
    final valeur =
        double.tryParse(correspondance.group(1)!.replaceAll(',', '.'));
    if (valeur == null) continue;
    final unite = correspondance.group(2)!;
    if (unite.startsWith('min') || unite == 'mn') {
      resultat = resultat.add(Duration(minutes: valeur.round()));
    } else if (unite.startsWith('h') ||
        unite.startsWith('hr') ||
        unite.startsWith('heur')) {
      resultat = resultat.add(Duration(minutes: (valeur * 60).round()));
    } else if (unite.startsWith('j') || unite.startsWith('jour')) {
      resultat = resultat.add(Duration(days: valeur.round()));
    } else if (unite.startsWith('sem')) {
      resultat = resultat.add(Duration(days: (valeur * 7).round()));
    } else if (unite.startsWith('moi')) {
      resultat = _ajouterMois(resultat, valeur);
    } else if (unite.startsWith('an') || unite.startsWith('ann')) {
      resultat = _ajouterMois(resultat, valeur * 12);
    } else {
      continue;
    }
    trouve = true;
  }
  if (trouve) return resultat;

  final nombre = double.tryParse(texte.replaceAll(',', '.'));
  if (nombre != null) {
    return debut.add(Duration(days: nombre.round()));
  }
  return null;
}

/// Calcule l'échéance d'un délai à partir de sa date de début et de sa durée.
DateTime? calculerEcheance(String? debut, String? duree) {
  final dateDebut = parserDate(debut);
  if (dateDebut == null) return null;
  return ajouterDuree(dateDebut, duree);
}

/// Nombre de jours restants avant l'échéance (négatif si dépassée).
int joursRestants(DateTime echeance, {DateTime? maintenant}) {
  final aujourdHui = dateSeule(maintenant ?? DateTime.now());
  return dateSeule(echeance).difference(aujourdHui).inDays;
}

/// Libellé court du délai : « Échéance dans 3 j », « Échéance dépassée »...
String libelleDelai(DateTime echeance, {DateTime? maintenant}) {
  final jours = joursRestants(echeance, maintenant: maintenant);
  if (jours < 0) {
    return jours == -1
        ? 'Échéance dépassée (1 j)'
        : 'Échéance dépassée (${-jours} j)';
  }
  if (jours == 0) return "Échéance aujourd'hui";
  if (jours == 1) return 'Échéance demain';
  return 'Échéance dans $jours j';
}

/// Date courte `JJ/MM/AAAA`.
String formatDateCourte(DateTime date) {
  final jour = date.day.toString().padLeft(2, '0');
  final mois = date.month.toString().padLeft(2, '0');
  return '$jour/$mois/${date.year}';
}
