import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Export d'un document : feuille de partage sur mobile, dialogue
/// "Enregistrer sous" sur ordinateur.
class ExportDocument {
  static const String _mimePdf = 'application/pdf';
  static const String _mimeWord =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

  /// Exporte un document PDF. Retourne `true` si le document a ete
  /// exporte/partage, `false` si l'utilisateur a annule.
  static Future<bool> pdf(Uint8List bytes, String nomFichier) =>
      _exporter(bytes, nomFichier, _mimePdf);

  /// Exporte un document Word (.docx).
  static Future<bool> word(Uint8List bytes, String nomFichier) =>
      _exporter(bytes, nomFichier, _mimeWord);

  static Future<bool> _exporter(
    Uint8List bytes,
    String nomFichier,
    String mimeType,
  ) async {
    if (Platform.isAndroid || Platform.isIOS) {
      final dir = await getTemporaryDirectory();
      final fichier = File(p.join(dir.path, nomFichier));
      await fichier.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(fichier.path, mimeType: mimeType)],
        subject: nomFichier,
      ));
      return true;
    }
    final destination = await FilePicker.saveFile(
      dialogTitle: 'Enregistrer le document',
      fileName: nomFichier,
      bytes: bytes,
      mimeType: mimeType,
    );
    return destination != null;
  }
}
