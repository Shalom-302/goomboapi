import 'package:intl/intl.dart';

/// Fonctions de mise en forme partagées (prix, surfaces, dates).
class Formatters {
  const Formatters._();

  /// Espace insécable : empêche un prix d'être coupé en fin de ligne.
  static const String _nbsp = '\u00A0';

  /// Sépare les milliers par une espace : `21000000` → `21 000 000`.
  static String thousands(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer(value < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(_nbsp);
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  /// Prix en francs CFA : `21 000 000 FCFA`.
  static String fcfa(int value) => '${thousands(value)}${_nbsp}FCFA';

  /// Forme courte pour les cartes : `450 M FCFA`, `22,5 M FCFA`,
  /// `1,2 Md FCFA`. En dessous d'un million, le prix complet.
  static String fcfaShort(int value) {
    if (value.abs() < 1000000) return fcfa(value);
    final billions = value.abs() >= 1000000000;
    final scaled = value / (billions ? 1000000000 : 1000000);
    // Une décimale au plus, sans « ,0 » inutile ; virgule à la française.
    var text = scaled.toStringAsFixed(1);
    if (text.endsWith('.0')) text = text.substring(0, text.length - 2);
    text = text.replaceAll('.', ',');
    return '$text$_nbsp${billions ? 'Md' : 'M'}${_nbsp}FCFA';
  }

  /// Prix au mètre carré : `35 000 FCFA/m²`.
  static String fcfaPerM2(int value) => '${thousands(value)}${_nbsp}FCFA/m²';

  /// Superficie : `600 m²`.
  static String area(int value) => '${thousands(value)}${_nbsp}m²';

  /// Date longue : `12 décembre 2026`.
  static String date(DateTime value) =>
      DateFormat('d MMMM y', 'fr_FR').format(value);

  /// Date + heure : `sam. 12 déc. à 10:00`.
  static String dateTime(DateTime value) =>
      DateFormat("EEE d MMM 'à' HH:mm", 'fr_FR').format(value);

  /// Jour court pour les sélecteurs : `sam. 12`.
  static String shortDay(DateTime value) =>
      DateFormat('EEE d', 'fr_FR').format(value);

  /// Distance approximative : `à 800 m`, `à 2,3 km` (CONTRAT §7). La valeur
  /// reçue est déjà arrondie à la centaine de mètres par le serveur.
  static String distance(int meters) {
    final served = meters < 100 ? 100 : meters;
    if (served < 1000) return 'à $served${_nbsp}m';
    final km = (served / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return 'à $km${_nbsp}km';
  }

  /// Durée d'un bara : `45 min`, `2 h`, `2 h 30`.
  static String duration(int minutes) {
    if (minutes < 60) return '$minutes${_nbsp}min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0
        ? '$h${_nbsp}h'
        : '$h${_nbsp}h$_nbsp${m.toString().padLeft(2, '0')}';
  }

  /// Compte à rebours de la disponibilité : `1 h 42 min`, `8 min 05 s`.
  static String countdown(Duration left) {
    if (left.isNegative) return '0${_nbsp}min';
    final h = left.inHours;
    final m = left.inMinutes % 60;
    final s = left.inSeconds % 60;
    if (h > 0) {
      return '$h${_nbsp}h$_nbsp${m.toString().padLeft(2, '0')}${_nbsp}min';
    }
    return '$m${_nbsp}min$_nbsp${s.toString().padLeft(2, '0')}${_nbsp}s';
  }

  /// Note moyenne : `4,6`.
  static String rating(double value) =>
      value.toStringAsFixed(1).replaceAll('.', ',');

  /// Heure seule : `14:05`.
  static String time(DateTime value) =>
      DateFormat('HH:mm', 'fr_FR').format(value);

  /// Moment d'un message ou d'une notification : l'heure pour aujourd'hui,
  /// `hier`, sinon `12 déc.`.
  static String relativeDay(DateTime value, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final days = DateTime(today.year, today.month, today.day)
        .difference(DateTime(value.year, value.month, value.day))
        .inDays;
    if (days <= 0) return time(value);
    if (days == 1) return 'hier';
    return DateFormat('d MMM', 'fr_FR').format(value);
  }
}
