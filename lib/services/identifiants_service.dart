import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Identifiants memorises pour la prochaine connexion.
class IdentifiantsMemorises {
  const IdentifiantsMemorises({
    required this.identifiant,
    required this.motDePasse,
    this.biometrie = false,
  });

  final String identifiant;
  final String motDePasse;

  /// Vrai si l'utilisateur a autorise la connexion par empreinte / visage.
  final bool biometrie;
}

/// Memorise les identifiants dans le stockage securise du systeme :
/// Keystore Android, Keychain iOS/macOS, Credential Manager Windows,
/// libsecret Linux.
///
/// Sur Windows, Credential Manager (flutter_secure_storage) est remplace par un
/// fichier local dans le dossier de donnees de l'application : l'acces au
/// Credential Manager au demarrage provoquait une corruption de tas
/// intermittente (0xc0000374 dans ntdll.dll). Les autres plateformes gardent
/// le stockage securise natif.
///
/// Toutes les erreurs sont absorbees : l'application continue de fonctionner
/// sans memorisation si le stockage n'est pas disponible.
class IdentifiantsService {
  static const _cleIdentifiant = 'gpm.identifiant';
  static const _cleMotDePasse = 'gpm.mot_de_passe';
  static const _cleBiometrie = 'gpm.biometrie';
  static const _nomFichierWindows = 'gpm_identifiants.json';

  static const FlutterSecureStorage _stockage = FlutterSecureStorage();

  static Future<File> _fichierWindows() async {
    final dossier = await getApplicationSupportDirectory();
    return File(p.join(dossier.path, _nomFichierWindows));
  }

  static Future<Map<String, dynamic>?> _lireWindows() async {
    try {
      final fichier = await _fichierWindows();
      if (!await fichier.exists()) return null;
      final decode = jsonDecode(await fichier.readAsString());
      if (decode is! Map) return null;
      return decode.map((key, value) => MapEntry(key.toString(), value));
    } catch (e) {
      debugPrint('IdentifiantsService._lireWindows : $e');
      return null;
    }
  }

  static Future<void> _ecrireWindows(Map<String, dynamic> donnees) async {
    try {
      final fichier = await _fichierWindows();
      await fichier.parent.create(recursive: true);
      await fichier.writeAsString(jsonEncode(donnees));
    } catch (e) {
      debugPrint('IdentifiantsService._ecrireWindows : $e');
    }
  }

  /// Retourne les identifiants memorises, ou null si aucun.
  Future<IdentifiantsMemorises?> charger() async {
    if (Platform.isWindows) {
      final donnees = await _lireWindows();
      if (donnees == null) return null;
      final identifiant = donnees['identifiant'] as String?;
      final motDePasse = donnees['motDePasse'] as String?;
      if (identifiant == null ||
          identifiant.trim().isEmpty ||
          motDePasse == null ||
          motDePasse.isEmpty) {
        return null;
      }
      return IdentifiantsMemorises(
        identifiant: identifiant,
        motDePasse: motDePasse,
        biometrie: donnees['biometrie'] == true,
      );
    }
    try {
      final identifiant = await _stockage.read(key: _cleIdentifiant);
      final motDePasse = await _stockage.read(key: _cleMotDePasse);
      if (identifiant == null ||
          identifiant.trim().isEmpty ||
          motDePasse == null ||
          motDePasse.isEmpty) {
        return null;
      }
      final biometrie = await _stockage.read(key: _cleBiometrie);
      return IdentifiantsMemorises(
        identifiant: identifiant,
        motDePasse: motDePasse,
        biometrie: biometrie == '1',
      );
    } catch (e) {
      debugPrint('IdentifiantsService.charger : $e');
      return null;
    }
  }

  /// Enregistre (ou met a jour) les identifiants memorises.
  Future<void> memoriser(
    String identifiant,
    String motDePasse, {
    bool biometrie = false,
  }) async {
    if (Platform.isWindows) {
      await _ecrireWindows({
        'identifiant': identifiant.trim(),
        'motDePasse': motDePasse,
        'biometrie': biometrie,
      });
      return;
    }
    try {
      await _stockage.write(key: _cleIdentifiant, value: identifiant.trim());
      await _stockage.write(key: _cleMotDePasse, value: motDePasse);
      await _stockage.write(key: _cleBiometrie, value: biometrie ? '1' : '0');
    } catch (e) {
      debugPrint('IdentifiantsService.memoriser : $e');
    }
  }

  /// Active ou desactive la connexion biometrique sans changer le mot de passe.
  Future<void> definirBiometrie(bool actif) async {
    if (Platform.isWindows) {
      final donnees = await _lireWindows() ?? <String, dynamic>{};
      await _ecrireWindows({...donnees, 'biometrie': actif});
      return;
    }
    try {
      await _stockage.write(key: _cleBiometrie, value: actif ? '1' : '0');
    } catch (e) {
      debugPrint('IdentifiantsService.definirBiometrie : $e');
    }
  }

  /// Oublie totalement les identifiants memorises.
  Future<void> oublier() async {
    if (Platform.isWindows) {
      try {
        final fichier = await _fichierWindows();
        if (await fichier.exists()) await fichier.delete();
      } catch (e) {
        debugPrint('IdentifiantsService.oublier : $e');
      }
      return;
    }
    try {
      await _stockage.delete(key: _cleIdentifiant);
      await _stockage.delete(key: _cleMotDePasse);
      await _stockage.delete(key: _cleBiometrie);
    } catch (e) {
      debugPrint('IdentifiantsService.oublier : $e');
    }
  }
}
