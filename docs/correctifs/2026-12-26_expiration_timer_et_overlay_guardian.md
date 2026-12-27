# Correctif — Expiration du timer & persistance de l'overlay de session (Guardian)

- **Date** : 2026-12-26
- **Périmètre** : `:guardian` (`GuardianEngine.kt`, `GuardianWatcherService.kt`)

## Symptômes
1. Un utilisateur pouvait rester plus longtemps sur une application (ex. YouTube) même après dépassement du timer / de la session.
2. Quitter une application (switch direct vers une autre app, retour à Custos, écran éteint/verrouillé, ou événement `TYPE_WINDOW_STATE_CHANGED` manqué) ne faisait pas disparaître l'overlay flottant de session.

## Causes racines
1. **Expulsion HOME uniquement sur transition** (`GuardianEngine.kt`) : `GuardianWatcherService.forceHomeIfBlocked()` n'était appelé que pour `pkg in toBlock` (`newlyBlocked - activeBlockedApps`). Si le `goHome()` initial était ignoré à cause du cooldown (`HOME_COOLDOWN_MS`), ou si l'utilisateur restait dans l'app après transition, aucun nouvel ordre HOME n'était émis aux ticks suivants.
2. **Dérive silencieuse de `currentForegroundApp`** (`GuardianWatcherService.kt`) : la variable n'était mise à jour que sur `TYPE_WINDOW_STATE_CHANGED`, sans réconciliation périodique avec `rootInActiveWindow?.packageName`. Si Android omettait un événement (gestes, Récents, sortie plein écran/PiP), l'app précédente restait figée au premier plan.
3. **Fin de session trop restrictive** (`GuardianEngine.kt`) : les sessions actives n'étaient fermées que lorsque `currentApp in launcherPackages(ctx)`. Pas de fermeture lors d'un switch direct vers une autre app, ni sur écran éteint/verrouillé (`!isInteractive` / `isKeyguardLocked`), ni à l'ouverture de Custos UI.
4. **Condition de course sur l'overlay** (`GuardianWatcherService.kt`) : `overlayHandler.post` dans `applySessionOverlay()` pouvait appliquer un texte non-null obsolète envoyé par le heartbeat juste après un `applySessionOverlay(null)` déclenché par un changement de fenêtre.

## Correctifs appliqués
- **`GuardianWatcherService.kt`** :
  - Ajout de `readLiveForegroundPackage()` et `reconcileForegroundApp(nowMs)` appelés à chaque tick (1s) et dans `forceHomeIfBlocked()`.
  - Vérification `screenOffOrLocked` (`!pm.isInteractive || km.isKeyguardLocked`) dans le heartbeat : arrêt de la session active via `GuardianEngine.onScreenOffOrLocked(...)` et masquage immédiat de l'overlay.
  - Ajout d'un compteur monotone `overlayGeneration` dans `applySessionOverlay(text)` pour rejeter toute mise à jour asynchrone obsolète.
  - Durcissement de `forceHomeIfBlocked()` avec vérification de la fenêtre active réelle (évite les faux retours HOME si l'utilisateur a déjà basculé sur une app autorisée).
- **`GuardianEngine.kt`** :
  - Ajout de `sessionLeftAtMs` et `SESSION_LEAVE_GRACE_MS = 3_000L` : fermeture immédiate sur écran éteint/verrouillé, retour Home ou ouverture de Custos UI/Guardian ; fermeture après 3s de switch direct vers une autre application.
  - Ajout de `GuardianEngine.onScreenOffOrLocked(ctx, nowMs)`.
  - Ré-émission systématique de `updateSessionOverlay(null)` et `forceHomeIfBlocked()` à chaque tick tant que `currentApp in activeBlockedApps`.

> **Important** : ce correctif touche `:guardian`. Il doit obligatoirement être compilé et signé via le workflow officiel GitHub Actions (`release.yml`) sous Time-Lock, jamais avec une clé locale.
