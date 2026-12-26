import 'package:equatable/equatable.dart';

/// Les 13 communes du Grand Abidjan (CONTRAT §3) et leur centre.
enum Commune {
  abobo('abobo', 'Abobo', 5.4160, -4.0160),
  adjame('adjame', 'Adjamé', 5.3650, -4.0230),
  anyama('anyama', 'Anyama', 5.4940, -4.0520),
  attecoube('attecoube', 'Attécoubé', 5.3360, -4.0410),
  bingerville('bingerville', 'Bingerville', 5.3550, -3.8850),
  cocody('cocody', 'Cocody', 5.3600, -3.9670),
  koumassi('koumassi', 'Koumassi', 5.2970, -3.9480),
  marcory('marcory', 'Marcory', 5.3030, -3.9830),
  plateau('plateau', 'Plateau', 5.3230, -4.0180),
  portBouet('port_bouet', 'Port-Bouët', 5.2560, -3.9260),
  songon('songon', 'Songon', 5.3170, -4.2560),
  treichville('treichville', 'Treichville', 5.2950, -4.0080),
  yopougon('yopougon', 'Yopougon', 5.3390, -4.0850);

  const Commune(this.apiValue, this.label, this.latitude, this.longitude);

  final String apiValue;
  final String label;
  final double latitude;
  final double longitude;

  /// `null` si la valeur est absente ou inconnue.
  static Commune? fromApi(String? value) {
    for (final c in values) {
      if (c.apiValue == value) return c;
    }
    return null;
  }
}

/// Catégorie de bara (`Category` du contrat).
class JobCategory extends Equatable {
  const JobCategory({required this.id, required this.name, required this.slug});

  final int id;
  final String name;
  final String slug;

  @override
  List<Object?> get props => [id, name, slug];
}

/// Compétence d'un goomboiste.
class Skill extends Equatable {
  const Skill({required this.id, required this.name});

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

/// Un type de bara du catalogue (« Décharger un camion »).
class JobType extends Equatable {
  const JobType({
    required this.id,
    required this.name,
    required this.categoryId,
  });

  final int id;
  final String name;
  final int categoryId;

  @override
  List<Object?> get props => [id, name, categoryId];
}

/// Commune servie par `GET /communes` (libellé et centre).
class CommuneRef extends Equatable {
  const CommuneRef({
    required this.value,
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String value;
  final String label;
  final double latitude;
  final double longitude;

  Commune? get commune => Commune.fromApi(value);

  @override
  List<Object?> get props => [value, label, latitude, longitude];
}

/// Texte ramené en minuscules sans accent : la recherche dans le catalogue
/// ne tient compte ni de la casse ni des accents (comme `GET /job-types`).
String foldText(String input) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ’';
  const to = 'aaaaaaceeeeiiiinooooouuuuyyoa\'';
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    final ch = String.fromCharCode(rune);
    final i = from.indexOf(ch);
    if (i < 0) {
      buffer.write(ch);
    } else if (ch == 'œ') {
      buffer.write('oe');
    } else if (ch == 'æ') {
      buffer.write('ae');
    } else {
      buffer.write(to[i]);
    }
  }
  return buffer.toString().trim();
}

/// Types du catalogue correspondant à [query], dans l'ordre du catalogue.
/// Tous les mots saisis doivent apparaître dans le nom.
List<JobType> searchJobTypes(List<JobType> all, String query) {
  final words =
      foldText(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return all;
  return [
    for (final type in all)
      if (words.every(foldText(type.name).contains)) type,
  ];
}
