import 'package:flutter_test/flutter_test.dart';
import 'package:goombo/core/realtime/realtime_service.dart';
import 'package:goombo/core/utils/formatters.dart';
import 'package:goombo/core/utils/geo.dart';
import 'package:goombo/features/jobs/domain/entities/job.dart';
import 'package:goombo/features/jobs/presentation/widgets/job_widgets.dart';
import 'package:goombo/features/profile/domain/entities/profile.dart';

/// Les espaces insécables deviennent des espaces simples pour comparer.
String plain(String s) => s.replaceAll('\u00A0', ' ');

void main() {
  group('Distances (CONTRAT §7)', () {
    test('en dessous du kilomètre : « à 800 m »', () {
      expect(plain(Formatters.distance(800)), 'à 800 m');
    });

    test('au-delà : une décimale et une virgule', () {
      expect(plain(Formatters.distance(2300)), 'à 2,3 km');
      expect(plain(Formatters.distance(1000)), 'à 1,0 km');
    });

    test('jamais moins de 100 m', () {
      expect(plain(Formatters.distance(0)), 'à 100 m');
    });

    test('la distance est arrondie à la centaine de mètres, 100 m au moins', () {
      expect(Geo.roundDistance(849), 800);
      expect(Geo.roundDistance(850), 900);
      expect(Geo.roundDistance(12), 100);
    });
  });

  group('Positions floutées', () {
    test('deux points de la même maille donnent le même centre', () {
      const a = GeoPoint(5.3961, -3.9904);
      const b = GeoPoint(5.3989, -3.9941);
      expect(Geo.gridCenter(a, Geo.jobCell), Geo.gridCenter(b, Geo.jobCell));
    });

    test('le centre de maille reste à moins d\'une maille du point exact', () {
      const exact = GeoPoint(5.39612, -3.99047);
      final blurred = Geo.gridCenter(exact, Geo.jobCell);
      expect(blurred == exact, isFalse);
      expect((blurred.latitude - exact.latitude).abs(), lessThan(Geo.jobCell));
      expect((blurred.longitude - exact.longitude).abs(), lessThan(Geo.jobCell));
    });
  });

  group('Montants et durées', () {
    test('le montant porte son unité', () {
      expect(plain(payText(5000, PayUnit.forfait)), '5 000 FCFA pour la mission');
      expect(plain(payText(1500, PayUnit.heure)), '1 500 FCFA par heure');
      expect(plain(payText(10000, PayUnit.jour)), '10 000 FCFA par jour');
    });

    test('durées lisibles', () {
      expect(plain(Formatters.duration(45)), '45 min');
      expect(plain(Formatters.duration(120)), '2 h');
      expect(plain(Formatters.duration(150)), '2 h 30');
    });

    test('compte à rebours de la disponibilité', () {
      expect(
        plain(Formatters.countdown(const Duration(hours: 1, minutes: 42))),
        '1 h 42 min',
      );
      expect(
        plain(Formatters.countdown(const Duration(minutes: 8, seconds: 5))),
        '8 min 05 s',
      );
    });
  });

  group('Réputation', () {
    test('« Nouveau » sans avis, jamais « 0 »', () {
      expect(reputationText(null, 0), 'Nouveau');
      expect(reputationText(0, 0), 'Nouveau');
    });

    test('note à une décimale et nombre d\'avis', () {
      expect(reputationText(4.6, 12), '4,6 (12 avis)');
      expect(reputationText(5, 2), '5,0 (2 avis)');
    });
  });

  group('Temps réel', () {
    test('l\'adresse du WebSocket dérive de celle de l\'API', () {
      expect(realtimeUrl('https://hote.ci/api/v1'), 'wss://hote.ci/api/v1/ws');
      expect(realtimeUrl('http://10.0.2.2:8000/api/v1/'),
          'ws://10.0.2.2:8000/api/v1/ws');
    });

    test('reconnexion progressive de 1 s à 30 s', () {
      expect(reconnectDelay(0), const Duration(seconds: 1));
      expect(reconnectDelay(1), const Duration(seconds: 2));
      expect(reconnectDelay(3), const Duration(seconds: 8));
      expect(reconnectDelay(5), const Duration(seconds: 30));
      expect(reconnectDelay(40), const Duration(seconds: 30));
    });
  });
}
