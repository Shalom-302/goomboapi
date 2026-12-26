import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:goombo/features/auth/domain/entities/auth_user.dart';
import 'package:goombo/features/conversations/presentation/screens/chat_screen.dart';
import 'package:goombo/features/conversations/presentation/screens/conversations_screen.dart';
import 'package:goombo/features/home/presentation/screens/home_screen.dart';
import 'package:goombo/features/jobs/domain/entities/job.dart';
import 'package:goombo/features/jobs/presentation/screens/explore_screen.dart';
import 'package:goombo/features/jobs/presentation/screens/job_detail_screen.dart';
import 'package:goombo/features/jobs/presentation/screens/job_team_screen.dart';
import 'package:goombo/features/jobs/presentation/screens/job_type_picker_screen.dart';
import 'package:goombo/features/jobs/presentation/screens/my_jobs_screen.dart';
import 'package:goombo/features/jobs/presentation/screens/publish_screen.dart';
import 'package:goombo/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:goombo/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:goombo/features/profile/presentation/screens/profile_screen.dart';
import 'package:goombo/features/profile/presentation/screens/public_profile_screen.dart';
import 'package:goombo/features/reports/presentation/screens/report_screen.dart';
import 'package:goombo/features/reviews/presentation/screens/review_screen.dart';
import 'package:goombo/shared/mock/mock_store.dart';

/// Chaque écran du parcours s'affiche hors ligne, sur le jeu de
/// démonstration, sans erreur de mise en page.
void main() {
  final store = MockStore.instance;

  setUpAll(() => initializeDateFormatting('fr_FR'));

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    store
      ..latency = Duration.zero
      ..simulate = false
      ..clock = DateTime.now
      ..reset();
    // Awa Koné, la donneuse du jeu de démonstration.
    store.currentUser = const AuthUser(
      id: 2,
      phone: '2250700000002',
      fullName: 'Awa Koné',
      roles: ['user'],
    );
  });

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp(home: screen)),
    );
    // Les lectures du magasin se terminent en quelques tours de boucle.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    // Démonter l'écran arrête ses minuteries.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  }

  int jobId(JobStatus status, {int owner = 2}) => store.jobs
      .firstWhere((j) => j.ownerId == owner && j.status == status)
      .id;

  testWidgets('M1 Accueil', (t) => show(t, const HomeScreen()));
  testWidgets('M2 Explorer', (t) => show(t, const ExploreScreen()));
  testWidgets('M3 Détail (donneuse, ouvert)',
      (t) => show(t, JobDetailScreen(jobId: jobId(JobStatus.open))));
  testWidgets('M3 Détail (en cours)',
      (t) => show(t, JobDetailScreen(jobId: jobId(JobStatus.inProgress))));
  testWidgets('M3 Détail (terminé)',
      (t) => show(t, JobDetailScreen(jobId: jobId(JobStatus.completed))));
  testWidgets('M3 Détail (bara d\'un autre)',
      (t) => show(t, JobDetailScreen(jobId: jobId(JobStatus.open, owner: 6))));
  testWidgets('M4 Publier', (t) => show(t, const PublishScreen()));
  testWidgets('M4 Quel bara ?', (t) => show(t, const JobTypePickerScreen()));
  testWidgets('M7 Équipe',
      (t) => show(t, JobTeamScreen(jobId: jobId(JobStatus.open))));
  testWidgets('M8 Mes bara', (t) => show(t, const MyJobsScreen()));
  testWidgets('M9 Notifications', (t) => show(t, const NotificationsScreen()));
  testWidgets('M10 Profil public',
      (t) => show(t, const PublicProfileScreen(userId: 3, jobId: 1)));
  testWidgets('M11 Mon profil', (t) => show(t, const ProfileScreen()));
  testWidgets('M12 Modifier mon profil',
      (t) => show(t, const EditProfileScreen()));
  testWidgets('M13 Messages', (t) => show(t, const ConversationsScreen()));
  testWidgets('M14 Conversation', (t) {
    return show(t, ChatScreen(conversationId: store.conversations.first.id));
  });
  testWidgets('M15 Signaler', (t) => show(t, const ReportScreen(jobId: 1)));
  testWidgets('M16 Donner mon avis', (t) {
    final pending = store.pendingReviews(2).single;
    return show(
      t,
      ReviewScreen(jobId: pending.jobId, userId: pending.target.id),
    );
  });
}
