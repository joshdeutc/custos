# Diagnostic à distance sans ADB (HTTP sur Tailscale — Lecture seule)

Les 3 éditions de Custos embarquent **`RemoteDiagServer.kt`**, un mini serveur HTTP **strictement lecture seule (`GET` uniquement)** lancé automatiquement par `LimitService` dès le démarrage du téléphone (`BootReceiver`).

Il permet d'inspecter les logs, la whitelist, les quotas, les sessions et l'état des applications **de n'importe où (4G/5G, même après un redémarrage)** sans jamais avoir besoin d'ADB, de Shizuku ni de Wi-Fi.

---

## 1. Ports dédiés (aucun conflit si plusieurs éditions cohabitent)

| Édition | Package | Port | Exemple Pixel 8a (`100.104.70.72`) |
|---|---|---|---|
| **Custos Supremus** | `com.jo.selfcontrol.ultimate` | **`18765`** | `http://100.104.70.72:18765/status` |
| **Custos Ultimus** | `com.jo.custos.ultimus.app` | **`18766`** | `http://100.100.229.39:18766/status` *(Samsung)* |
| **Custos Studio** | `com.custos.studio.app` | **`18767`** | `http://100.104.70.72:18767/status` |

---

## 2. Sécurité & Isolation réseau
* **Filtrage IP strict avant lecture de la requête** : seules les connexions provenant du réseau **Tailscale** (`100.64.0.0/10` en IPv4, `fd7a:115c:a1e0::/48` en IPv6) ou de la boucle locale (`127.0.0.1` / `::1`) sont acceptées. Toute autre IP (Wi-Fi public, LAN local, internet) est immédiatement rejetée et fermée.
* **100 % lecture seule** : uniquement `GET` / `HEAD` (`405 Method Not Allowed` pour `POST`/`PUT`/`DELETE`). Aucune modification de règle ni porte dérobée.

---

## 3. Endpoints disponibles

```powershell
# Vue complète (statut + limites + whitelist + usage + sessions + délais + 80 logs + logcat)
curl.exe -s http://100.104.70.72:18765/all

# Index et état de santé (Service, Accessibilité, Guardian IPC, Device Owner, IP Tailscale)
curl.exe -s http://100.104.70.72:18765/
curl.exe -s http://100.104.70.72:18765/status

# État détaillé d'une ou plusieurs apps (ex: Instagram ou Custos Studio)
curl.exe -s "http://100.104.70.72:18765/packages?q=insta"
curl.exe -s "http://100.104.70.72:18765/packages?q=custos"

# Règles, Whitelist, Temps d'utilisation réel (UsageStats), Sessions, Délais, Règles d'écran
curl.exe -s http://100.104.70.72:18765/limits
curl.exe -s http://100.104.70.72:18765/whitelist
curl.exe -s http://100.104.70.72:18765/usage
curl.exe -s http://100.104.70.72:18765/sessions
curl.exe -s http://100.104.70.72:18765/delay
curl.exe -s http://100.104.70.72:18765/screen-rules

# Journaux (events.log & logcat du processus Custos)
curl.exe -s "http://100.104.70.72:18765/events?n=200"
curl.exe -s "http://100.104.70.72:18765/logcat?n=200"
```
