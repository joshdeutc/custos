# Correctif — Appel immédiat à `startForeground()` dans `LimitService.onCreate()`

- **Date** : 2026-12-27
- **Périmètre** : `app/.../LimitService.kt`

## Cause racine
Même bug que sur Custos Studio : `startForeground()` était appelé après `GuardianClient.init()`, `DeviceOwnerHelper`, `InstallBlockManager.enforce()` et `WhitelistManager.enforce()`, exposant le service à `ForegroundServiceDidNotStartInTimeException` au démarrage à froid ou après mise à jour.

## Correctif appliqué
Déplacement de `createNotificationChannel()`, `startForeground(NOTIFICATION_ID, buildNotification("Starting..."))` et `isRunning = true` tout au début de `LimitService.onCreate()`.
