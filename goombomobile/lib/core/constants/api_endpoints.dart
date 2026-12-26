/// Chemins relatifs des endpoints du backend GOOMBO (FastAPI).
///
/// Ces chemins ne contiennent PAS l'URL de base : celle-ci est ajoutée
/// automatiquement par Dio via `AppEnvironment.apiBaseUrl` (qui inclut déjà
/// le préfixe `/api/v1`). Tous les identifiants sont des ENTIERS.
class ApiEndpoints {
  const ApiEndpoints._();

  // --- Authentification : numéro WhatsApp + code à usage unique ---
  static const String requestOtp = '/auth/whatsapp/request-otp';
  static const String verifyOtp = '/auth/whatsapp/verify-otp';
  static const String refreshToken = '/auth/refresh';
  static const String currentUser = '/auth/me';
  static const String logout = '/auth/logout';

  // --- Référentiels ---
  static const String categories = '/categories';
  static const String jobTypes = '/job-types';
  static const String skills = '/skills';
  static const String communes = '/communes';

  // --- Profils ---
  static const String myProfile = '/profile/me';
  static const String myProfilePhoto = '/profile/me/photo';
  static String profile(int userId) => '/profiles/$userId';
  static String profileReviews(int userId) => '/profiles/$userId/reviews';

  // --- Disponibilité ---
  static const String myAvailability = '/availability/me';
  static const String activateAvailability = '/availability/activate';
  static const String deactivateAvailability = '/availability/deactivate';
  static const String availabilityNearby = '/availability/nearby';

  // --- Bara ---
  static const String jobs = '/jobs';
  static const String jobsNearby = '/jobs/nearby';
  static const String myJobs = '/jobs/mine';
  static const String jobPhotos = '/jobs/photos';
  static String job(int id) => '/jobs/$id';
  static String cancelJob(int id) => '/jobs/$id/cancel';
  static String startJob(int id) => '/jobs/$id/start';
  static String completeJob(int id) => '/jobs/$id/complete';
  static String applyJob(int id) => '/jobs/$id/apply';
  static String withdrawJob(int id) => '/jobs/$id/withdraw';
  static String jobCandidates(int id) => '/jobs/$id/candidates';
  static String releaseCandidate(int id) => '/jobs/$id/release';
  static const String myCandidates = '/candidates/mine';

  // --- Avis ---
  static String jobReviews(int id) => '/jobs/$id/reviews';
  static const String pendingReviews = '/reviews/pending';

  // --- Signalements ---
  static const String reports = '/reports';

  // --- Messagerie ---
  static String jobConversations(int id) => '/jobs/$id/conversations';
  static const String conversations = '/conversations';
  static const String conversationsUnreadCount = '/conversations/unread-count';
  static String conversationMessages(int id) => '/conversations/$id/messages';
  static String readConversation(int id) => '/conversations/$id/read';

  // --- Notifications ---
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static String readNotification(int id) => '/notifications/$id/read';
  static const String readAllNotifications = '/notifications/read-all';
}
