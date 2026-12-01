# RockFall — Essais sur téléphones (phase 7)

But : valider la release candidate sur **au moins deux téléphones de gamme différente** (un récent, un ancien ou
d'entrée de gamme), si possible l'un avec une encoche ou un trou d'appareil photo.

## Préparer l'APK

APK de débogage (installable tout de suite, signé avec le keystore de debug de Godot) :

```powershell
powershell -ExecutionPolicy Bypass -File tools\android_release.ps1 -Debug
```

APK de publication signé (voir l'en-tête de `tools\android_release.ps1` pour créer le keystore une fois) :

```powershell
powershell -ExecutionPolicy Bypass -File tools\android_release.ps1 -Keystore C:\chemin\rockfall.keystore -Alias rockfall
```

Le script installe l'APK sur chaque téléphone branché en USB (débogage USB activé). Passer d'un APK de débogage à
un APK signé (ou l'inverse) demande de **désinstaller d'abord** l'application : Android refuse une mise à jour
signée par une autre clé.

## Fiche par téléphone

Noter pour chaque téléphone : modèle, version d'Android, taille d'écran, encoche oui / non.

### 1. Affichage et zones sûres

- [ ] Menus : rien n'est caché par l'encoche, les coins arrondis ou la barre de gestes.
- [ ] En partie : le bandeau du haut est entièrement visible, sous l'encoche.
- [ ] Le pavé et les boutons sont au-dessus de la barre de gestes ; un balayage depuis le bas n'est pas pris
      pour un appui.
- [ ] Le texte est lisible (pseudo, classement, chronomètre, résultats).
- [ ] L'icône de l'application s'affiche bien dans le lanceur (ronde ou carrée selon le téléphone).

### 2. Commandes tactiles

- [ ] Pression courte sur le pavé : exactement une case.
- [ ] Maintien : déplacement continu ; changer de direction sans lever le doigt.
- [ ] Multitouch : garder le pouce sur le pavé et appuyer sur Creuser, Étai ou TNT de l'autre main ; le mineur
      ne s'arrête pas.
- [ ] Réglages > Taille à 70 %, 100 % et 140 % : les commandes ne se chevauchent pas (au-delà d'environ 105 %,
      les boutons passent en colonne).
- [ ] Main : Gaucher ; le pavé passe à droite, les boutons à gauche.
- [ ] Pavé : Sous le pouce ; le pavé est caché, poser le pouce n'importe où sous le bandeau (hors boutons) le fait
      apparaître dessous ; il suit le pouce
      et disparaît au relâcher. Un appui sur un bouton ne fait pas apparaître le pavé.
- [ ] Opacité à 40 % : les commandes laissent voir la grotte, restent repérables.

### 3. Vibrations

- [ ] Courte vibration en ramassant un cristal, plus marquée en sécurisant le butin, forte à la mort, moyenne
      quand une dynamite explose près du joueur ; petit tic sur les boutons.
- [ ] Réglages > Vibrer : Non ; plus aucune vibration.

### 4. Performances

Activer Réglages > Compteur, puis jouer une partie à 4 bots Difficile sur une grande grotte générée (50 × 50).

| Mesure | Téléphone 1 | Téléphone 2 |
|---|---|---|
| img/s, 60 img/s, Lumières Oui | | |
| img/s, 60 img/s, Lumières Non | | |
| img/s, 30 img/s | | |
| CPU / GPU (ms) | | |
| Dessins | | |
| Chauffe et batterie après 10 min | | |

- [ ] 60 img/s tenues sur le téléphone récent ; sinon noter quand ça baisse (explosions, éboulements…).
- [ ] Sur le téléphone ancien : 30 img/s et/ou Lumières Non donnent une partie fluide.
- [ ] Pas d'à-coups visibles quand la musique change de morceau.

Repère sur PC (RTX 5070 Ti, `tests/perf_check.gd`) : 60 img/s stables, aucune image lente, rendu 0,3 ms CPU et
0,1 ms GPU, environ 540 dessins par image. Le nombre de dessins est le point à surveiller sur téléphone.

### 5. Son et réglages

- [ ] Musique et Effets de 0 à 100 % : le volume suit ; « Coupé » coupe vraiment.
- [ ] Les réglages sont conservés après avoir quitté et relancé l'application.
- [ ] Par défaut : tout revient aux valeurs d'origine.

### 6. Cycle de vie Android

- [ ] Bouton ou geste Retour : en partie hors ligne, retour au menu Hors ligne ; au menu principal, quitte.
- [ ] Mettre l'application en arrière-plan pendant une partie puis revenir : pas de plantage, la musique reprend.
- [ ] Appel entrant ou notification pendant une partie : rien d'anormal au retour.
- [ ] Rotation du téléphone : l'écran reste en portrait.

### 7. En ligne (les deux téléphones)

- [ ] Créer un salon sur l'un, le rejoindre par code sur l'autre, jouer une partie complète.
- [ ] Wi-Fi puis données mobiles : déplacements fluides, pas de retour en arrière visible.
- [ ] Couper le réseau de l'un : l'autre continue, le butin du partant retombe.
