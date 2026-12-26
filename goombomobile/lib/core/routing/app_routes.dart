/// Chemins (URL) centralisés de toutes les routes de l'application.
///
/// On évite d'écrire les chaînes de caractères « en dur » dans le code :
/// une faute de frappe dans une route deviendrait une erreur silencieuse.
class AppRoutes {
  const AppRoutes._();

  /// Écran de démarrage : le temps de vérifier si une session existe.
  static const String splash = '/splash';

  /// Écran d'accueil pour les visiteurs non connectés.
  static const String welcome = '/welcome';

  /// Connexion par numéro WhatsApp (numéro → code → nom).
  static const String login = '/login';

  /// Application principale (barre de navigation et ses onglets).
  static const String home = '/home';

  // --- Écrans du domaine (CONTRAT §6) ---

  /// M2 Explorer : aussi un onglet ; la route sert aux liens directs.
  static const String explore = '/explore';

  /// M4 Publier un bara (aussi un onglet).
  static const String publish = '/publish';

  /// M5 Choisir le lieu sur la carte.
  static const String publishLocation = '/publish/location';

  /// M3 Détail d'un bara.
  static const String jobDetail = '/jobs/:id';
  static String jobDetailOf(int id) => '/jobs/$id';

  /// M6 Modifier un bara.
  static const String jobEdit = '/jobs/:id/edit';
  static String jobEditOf(int id) => '/jobs/$id/edit';

  /// M7 Équipe d'un bara.
  static const String jobCandidates = '/jobs/:id/candidates';
  static String jobCandidatesOf(int id) => '/jobs/$id/candidates';

  /// M16 Donner mon avis.
  static const String jobReview = '/jobs/:id/review/:userId';
  static String jobReviewOf(int jobId, int userId) =>
      '/jobs/$jobId/review/$userId';

  /// M8 Mes bara.
  static const String myJobs = '/my-jobs';

  /// M9 Notifications (aussi un onglet).
  static const String notifications = '/notifications';

  /// M10 Profil public.
  static const String publicProfile = '/profiles/:id';
  /// [jobId] : le bara partagé d'où l'on vient (sert à « Signaler »).
  static String publicProfileOf(int id, {int? jobId}) =>
      jobId == null ? '/profiles/$id' : '/profiles/$id?job_id=$jobId';

  /// M11 Mon profil (aussi un onglet).
  static const String profile = '/profile';

  /// M12 Modifier mon profil.
  static const String profileEdit = '/profile/edit';

  /// M13 Messages.
  static const String conversations = '/conversations';

  /// M14 Conversation.
  static const String conversation = '/conversations/:id';
  static String conversationOf(int id) => '/conversations/$id';

  /// M15 Signaler : le bara et la personne viennent de l'écran d'origine.
  static const String report = '/report';
  static String reportOf({int? jobId, int? userId}) {
    final query = [
      if (jobId != null) 'job_id=$jobId',
      if (userId != null) 'user_id=$userId',
    ].join('&');
    return query.isEmpty ? report : '$report?$query';
  }
}
