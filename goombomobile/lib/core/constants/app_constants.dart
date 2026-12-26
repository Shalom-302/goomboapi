/// Constantes « produit » globales et stables de l'application.
///
/// Le constructeur privé `._()` empêche d'instancier la classe : on
/// l'utilise uniquement comme conteneur de constantes statiques.
class AppConstants {
  const AppConstants._();

  static const String appName = 'GOOMBO';
  static const String appTagline = 'Les petits bara sont ici.';

  /// Clés utilisées pour le stockage sécurisé (flutter_secure_storage).
  static const String accessTokenKey = 'goombo_access_token';
  static const String refreshTokenKey = 'goombo_refresh_token';
  static const String cachedUserKey = 'goombo_cached_user';

  /// Nom du cookie dans lequel le backend lit le jeton de rafraîchissement.
  static const String refreshCookieName = 'goombo_refresh_token';

  /// Indicatif appliqué aux numéros saisis sans indicatif (Côte d'Ivoire).
  static const String defaultCountryCode = '225';

  /// Nombre de chiffres du code reçu sur WhatsApp.
  static const int otpLength = 6;

  /// Taille de page par défaut pour les listes paginées.
  static const int defaultPageSize = 20;

  // --- Listes fermées du domaine (zones, catégories proposées...) ---
}
