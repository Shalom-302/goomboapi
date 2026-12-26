# GOOMBO : livraison du 26 décembre 2026

« Les petits bara sont ici. » Application Android (Flutter), API (FastAPI), site de présentation et
back-office (Next.js). Dépôt : `github.com/Shalom-302/goomboapi`. Production : `https://goombo.kortex.sbs`.

## Ce qui est fait

**Application mobile**
- Inscription par numéro WhatsApp + nom ou pseudo. Rien d'autre.
- « Je suis disponible » : 2 heures, prolongeable, position effacée à la fin.
- Carte et liste des bara proches (5 / 10 / 20 km), exploration par catégorie, commune, montant.
- Publier un bara : choix dans un catalogue de 204 types (10 catégories) ou intitulé libre.
- Diffusion par cercles : les 5 goomboistes disponibles les plus proches, puis 5 km, 10 km, 20 km.
- Premier qui accepte, premier pris. Le goombosend peut écarter quelqu'un, la place se rouvre et
  le bara est reproposé.
- Chat en temps réel entre le goombosend et chaque goomboiste pris.
- Le goombosend démarre le bara, peut l'annuler à tout moment, le termine.
- Avis croisés : note de 1 à 5 et « ce qui n'a pas marché » ; réputation sur chaque profil.
- Notifications dans l'application, en direct quand elle est ouverte.
- Signalement d'un bara ou d'une personne.
- Une image par bara : sa photo, sinon l'image de sa catégorie.

**Back-office** (`/admin`, « Espace équipe » en bas du site)
- Tableau de bord : bara terminés (indicateur principal), taux, notes, activité.
- Membres : goomboistes, goombosends, suspendus ; fiche, avis reçus, suspension, réactivation.
- Signalements : à traiter, traités, classés sans suite, avec note.
- Bara : masquer, réafficher, forcer le cercle de diffusion suivant.
- Catalogue : catégories, types de bara, compétences. Réglages de la diffusion.

**Site** : page d'accueil avec téléchargement direct de l'APK, page de confidentialité.

## Ce qui a été vérifié

| Contrôle | Résultat |
|---|---|
| `agentsys check goombo --smoke` | backend, web, mobile, démarrage : tout passe ; 63 routes, 42 chemins mobiles et 26 chemins web tous connus de l'API |
| `agentsys parcours goombo` | 536 contrôles sur 536 contre l'API réelle, aucune erreur 500 |
| Tests mobiles | 92 tests, dont le cycle complet hors ligne |
| Build Android | deux APK construits et signés avec la clé d'envoi |

**Pas vérifié** : l'application n'a été lancée sur aucun téléphone (aucun appareil ni émulateur sur la
machine de construction). Les expirations automatiques (disponibilité de 2 h, bara dont la date
passe, clôture 24 h après la fin) et deux acceptations exactement simultanées ne sont couvertes que
par des essais au niveau des services, pas par les parcours.

## Fichiers livrés

- `livrables/apk/GOOMBO-0.1.0-demo.apk` : démonstration hors ligne (aucun réseau nécessaire).
- `livrables/apk/GOOMBO-0.1.0-prod.apk` : branché sur la production ; aussi servi par le site à
  `https://goombo.kortex.sbs/telecharger/goombo.apk`.
- `livrables/icone-512.png` : icône provisoire (à remplacer par le vrai logo).

## Démonstration hors ligne (APK demo)

Comptes proposés à l'écran de connexion, n'importe quel code à 6 chiffres :
- **Awa, goombosend** : publie des bara ; un goomboiste accepte environ 7 secondes après.
- **Koffi, goomboiste** : appuyer sur « Je suis disponible » ; un bara proche arrive environ
  6 secondes après.
- **Équipe GOOMBO, administrateur**.

L'autre partie est simulée (acceptation, réponse dans le chat, avis rendu). La carte s'affiche sur
fond uni sans réseau ; marqueurs et liste restent complets. Tout est remis à zéro à la fermeture.

## Clé de signature : à sauvegarder

Deux fichiers, volontairement hors de Git :
- `goombomobile/android/app/upload-keystore.jks`
- `goombomobile/android/key.properties`

Sans eux, aucune mise à jour ne peut être publiée sous la même identité. Les copier hors de cette
machine.

## Lancer en local

```
cd goombobackend && docker compose up -d          # API sur http://localhost:8197, jeu de démonstration chargé
cd goomboweb && npx yarn dev                      # site et back-office
cd goombomobile && flutter run                    # démonstration ; --dart-define=USE_MOCK=false pour l'API
```
Comptes locaux : `0700000001` (administrateur), `0700000002` Awa, `0700000003` à `0700000010`
goomboistes. Le code de connexion s'affiche dans le journal de l'API.

## Mettre à jour la production

```
python D:/agentsys/agentsys.py check goombo --smoke
python D:/agentsys/agentsys.py parcours goombo
python D:/agentsys/agentsys.py apk goombo --sign          # puis copier l'APK prod dans goomboweb/public/telecharger/goombo.apk
python D:/agentsys/agentsys.py ship goombo
python D:/agentsys/agentsys.py deploy goombo
python D:/agentsys/agentsys.py aab goombo                 # paquet Play Store (.aab), le jour venu
```
Le catalogue (catégories, types, compétences) se charge tout seul à chaque démarrage de l'API.
Le jeu de démonstration n'est PAS chargé en production : il fausserait les statistiques et
proposerait de faux bara à de vrais goomboistes.

## Hypothèses prises (détail au §11 de CONTRAT.md)

- Premier qui accepte, premier pris ; pas de sélection parmi des candidats (à l'inverse du cahier §6.2).
- Démarrer et terminer : gestes du goombosend seul, sans code à quatre chiffres.
- Un bara en cours non terminé se clôt 24 h après la fin prévue.
- Latitude / longitude et calcul de distance, sans PostGIS.
- Notifications dans l'application ; pas de push Firebase : application fermée, rien n'arrive.
- Carte OpenStreetMap, sans clé.
- Connexion par code WhatsApp, pas par SMS.
- Positions : jamais de point exact pour un tiers ; distance et rayon calculés depuis un point flouté.
- Tout est gratuit ; rien ne prépare un abonnement dans le code.

## Reste à faire

Avant le Play Store :
- Suppression de compte (dans l'application et par une page web) : exigée par Google.
- Texte de confidentialité à faire relire (aujourd'hui rédigé à partir du contrat, sans contact).
- Vrai logo et icône, captures d'écran, fiche du store, compte développeur.
- Conformité ARTCI (cahier §15).

Produit :
- Push Firebase (il faut un projet Firebase) : aujourd'hui un goomboiste dont l'application est
  fermée ne voit pas la proposition.
- Litiges arbitrés, journal des actions administratives, préférences de notification.
- Une image par type de bara (aujourd'hui une par catégorie, 10 images pour 204 types).
- Relire les 204 intitulés du catalogue, rédigés par un agent (`goombobackend/backend/referentiel.py`,
  modifiables dans le back-office).
- Photos d'un bara non modifiables après publication.

Technique :
- La limite de débit se fie à l'en-tête `X-Forwarded-For` : vérifier que la passerelle l'écrase.
- Messages d'erreur hérités encore en anglais (« Token has expired »).
- Positions de consultation présentes dans les journaux d'accès (paramètres d'URL).
- Le temps réel suppose un déploiement par AgentSysOps (route `/api/v1/ws` vers l'API) ; par Dokploy
  la messagerie en direct ne passerait pas.
