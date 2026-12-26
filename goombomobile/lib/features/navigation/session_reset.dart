import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/location/location_service.dart';
import '../availability/presentation/controllers/availability_controller.dart';
import '../conversations/presentation/controllers/conversation_controllers.dart';
import '../jobs/presentation/controllers/job_controllers.dart';
import '../notifications/presentation/controllers/notification_controllers.dart';
import '../profile/presentation/controllers/profile_controllers.dart';
import '../reviews/presentation/controllers/review_controllers.dart';
import 'navigation_container.dart';

/// Tout ce qui est en cache appartient au compte connecté : à la
/// déconnexion (ou au changement de compte), le prochain repart de zéro.
void resetSessionState(WidgetRef ref) {
  ref.invalidate(nearbyControllerProvider);
  ref.invalidate(exploreControllerProvider);
  ref.invalidate(exploreFilterProvider);
  ref.invalidate(myJobsControllerProvider);
  ref.invalidate(myJobsStatusProvider);
  ref.invalidate(myCandidatesControllerProvider);
  ref.invalidate(myCandidatesStatusProvider);
  ref.invalidate(homeRadiusProvider);
  ref.invalidate(homeShowZonesProvider);
  ref.invalidate(availabilityControllerProvider);
  ref.invalidate(notificationsControllerProvider);
  ref.invalidate(notificationsUnreadProvider);
  ref.invalidate(notificationsUnreadOnlyProvider);
  ref.invalidate(conversationsControllerProvider);
  ref.invalidate(conversationsUnreadProvider);
  ref.invalidate(myProfileControllerProvider);
  ref.invalidate(pendingReviewsProvider);
  ref.invalidate(lastPositionProvider);
  ref.invalidate(selectedTabProvider);
}
