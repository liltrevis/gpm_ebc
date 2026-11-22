import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/core/effectifs.dart';
import 'package:gpm_ebc/models/personnel.dart';

Personnel _personnel(String grade) {
  final p = Personnel(nomPrenoms: 'TEST $grade');
  p.gradeCode = grade;
  return p;
}

void main() {
  test('EffectifsResume total et detail X/Y/Z', () {
    final resume = EffectifsResume.from([
      _personnel('CNE'),
      _personnel('LTN'),
      _personnel('MDC'),
      _personnel('ADT'),
      _personnel('CLIER1'),
      _personnel('GRADE_INCONNU'),
    ]);

    expect(resume.total, 6);
    expect(resume.x, 2, reason: 'X = officiers');
    expect(resume.y, 2, reason: 'Y = sous-officiers');
    expect(resume.z, 1, reason: 'Z = militaires du rang');
  });

  test('EffectifsResume est vide sans personnel', () {
    final resume = EffectifsResume.from(const []);
    expect(resume.total, 0);
    expect(resume.x, 0);
    expect(resume.y, 0);
    expect(resume.z, 0);
  });
}
