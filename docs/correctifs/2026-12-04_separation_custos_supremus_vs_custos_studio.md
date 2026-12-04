# Correctif — Séparation d'identité, d'intents et d'anti-tamper entre Custos Supremus et Custos Studio (04/12/2026)

## 1. Symptôme observé
* Lorsque **Custos Supremus** (`com.jo.selfcontrol.ultimate`) et **Custos Studio** (`com.custos.studio.app`) étaient installés côte à côte sur le même Pixel 8a (`41111JEKB22083`) :
  * Les deux applications portaient exactement le même nom (`Custos`), la même icône violette et les mêmes titres de notifications, provoquant une confusion totale dans le lanceur et dans **Paramètres -> Accessibilité**.
  * Les deux applications se déclenchaient mutuellement leurs protections anti-tamper et partageaient les mêmes actions d'Intent (`com.jo.selfcontrol.ultimate.*`), ce qui renvoyait vers l'autre application ou expulsait vers l'écran d'accueil.

---

## 2. Cause racine
1. **Collision d'identité visuelle et textuelle** :
   * Les deux dépôts définissaient `<string name="app_name">Custos</string>` et le même dégradé violet (`#6366F1` -> `#9333EA`) dans `ic_launcher_background.xml`.
2. **Protection anti-tamper croisée sur le mot nu `"Custos"`** :
   * `GuardianWatcherService.kt` (Supremus) et `AppWatcherService.kt` (Studio) cherchaient la regex `\bCustos\b` sur les écrans Paramètres Android. Comme `"Custos"` est contenu dans `"Custos Supremus"` et `"Custos Guardian"`, les deux services d'accessibilité se protégeaient/bloquaient mutuellement.
3. **Restes codés en dur de `com.jo.selfcontrol.ultimate` dans `custos-studio`** :
   * `AppWatcherService.kt` (Studio) comparait encore `packageName == "com.jo.selfcontrol.ultimate"` au lieu de `this.packageName` (`com.custos.studio.app`).
   * `AndroidManifest.xml`, `MainActivity.kt`, `CommandReceiver.kt`, `WhitelistManager.kt`, `BlockedNotificationChoiceReceiver.kt`, `DailyResetReceiver.kt`, `InstallWindowReceiver.kt`, `DeviceOwnerHelper.kt` et `TestAutomationReceiver.kt` utilisaient toujours les actions d'Intent `com.jo.selfcontrol.ultimate.*`, entrant en collision directe avec Custos Supremus.

---

## 3. Correctif appliqué
### A. Dans `custos` (**Custos Supremus** — `com.jo.selfcontrol.ultimate` / `com.jo.custos.guardian`)
1. **Renommage officiel** en **Custos Supremus** et **Custos Supremus Guardian** dans [`app/src/main/res/values/strings.xml`](../../app/src/main/res/values/strings.xml), [`guardian/src/main/res/values/strings.xml`](../../guardian/src/main/res/values/strings.xml), [`LimitService.kt`](../../app/src/main/java/com/jo/selfcontrol/ultimate/LimitService.kt) et [`MainActivity.kt`](../../app/src/main/java/com/jo/selfcontrol/ultimate/MainActivity.kt).
2. **Icône distincte Obsidienne & Or** (`#0F172A` -> `#B45309`, cadenas `#FBBF24`) dans [`ic_launcher_background.xml`](../../app/src/main/res/drawable/ic_launcher_background.xml) et [`ic_launcher_foreground.xml`](../../app/src/main/res/drawable/ic_launcher_foreground.xml) pour la distinguer immédiatement de l'icône violette de **Custos** (Studio).
3. **Isolation de `PROTECTED_TARGETS`** dans [`GuardianWatcherService.kt`](../../guardian/src/main/java/com/jo/custos/guardian/GuardianWatcherService.kt) : retrait du mot nu `"Custos"` / `"Guardian"` au profit de `"Custos Supremus"`, `"Custos Supremus Guardian"`, `"Custos Guardian"` et des noms de packages `com.jo.*`.

### B. Dans `custos-studio` (**Custos** — `com.custos.studio.app`)
1. **Remplacement de `"com.jo.selfcontrol.ultimate"` par `this.packageName`** dans `AppWatcherService.kt`.
2. **Exclusion des éditions sœurs (`supremus`, `ultimus`, `guardian`)** et des nœuds `com.android.systemui` dans `checkSettingsForSelfControl()` afin que **Custos** ne réagisse qu'à ses propres écrans Paramètres.
3. **Préfixage complet des actions d'Intent** par `com.custos.studio.app.*` dans `AndroidManifest.xml` et tous les composants Kotlin (`MainActivity`, `CommandReceiver`, `WhitelistManager`, `BlockedNotificationChoiceReceiver`, `DailyResetReceiver`, `InstallWindowReceiver`, `DeviceOwnerHelper`, `TestAutomationReceiver`).
