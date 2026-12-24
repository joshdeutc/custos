# Portage UI Noir & Rouge + Correctifs logiques depuis Custos Studio (2026-12-24)

## Périmètre (strictement `:app` — `:guardian` et règles actives intacts)
Portage propre dans `Custos Supremus / Ultimus` des améliorations visuelles et logiques validées sur `Custos Studio`, **sans aucune modification** de `:guardian`, du Device Owner, du Time-Lock GitHub, des délais par défaut ni des règles actives.

## Modifications apportées
1. **Logo & icônes vectorielles (`app/src/main/res/drawable/`)** :
   - Nouveau logo cadenas Noir & Rouge (`ic_launcher_background.xml`, `ic_launcher_foreground.xml`).
   - Ajout des 6 icônes vectorielles (`ic_node_lock.xml`, `ic_node_clock.xml`, `ic_node_moon_star.xml`, `ic_node_shield_check.xml`, `ic_node_flame.xml`, `ic_node_scissors.xml`).
2. **Composants UI (`app/src/main/java/com/jo/selfcontrol/ultimate/ui/`)** :
   - `FeatureCircleView.kt` (palette obsidienne & cramoisi, textes adaptés au rayon du cercle, scrollbar masquée).
   - `ZoomableCanvasView.kt` (`hubCircle` figé, remise à zéro des transforms `translation`/`scale` au retour, annulation propre de `lineAnimator` et du runnable différé, callback `onZoomStateChanged`).
   - `TutorialDemoView.kt` (démos mini-smartphone 9s avec curseurs tactiles en bas à droite).
3. **Correctifs logiques (`LimitService.kt`, `SelfControlNotificationListener.kt`)** :
   - Restauration de `mutedPackages` depuis `BlockedNotificationManager.getCurrentlyMutedBySelfControl(this)` dans `onListenerConnected()`.
   - Arrêt de l'appel à `enforceLimit()` lorsque l'écran est éteint (`pm?.isInteractive == false`).
   - Vérification de `!isAppBlocked(pkg)` avant déblocage/démute lors de la suppression du dernier couvre-feu ou d'une limite d'app.

## Validation
- Compilation `:app:assembleMeDebug` réussie (`BUILD SUCCESSFUL`).
