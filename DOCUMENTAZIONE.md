# Hub-ME – Documentazione tecnica e delle procedure

Prototipo Android per l'hackathon **"Messina in Tasca"** (consegna 8 dicembre 2026).
Repository privato: https://github.com/albax-09/HUB-ME (ramo `main`).

---

## 1. Tecnologie usate

| Ambito | Strumento | Versione | A cosa serve |
|---|---|---|---|
| Framework | Flutter / Dart | 3.50.1 / 3.14 | App Android |
| Interfaccia | `material_ui` (Material 3) | ^1.11.1 | Componenti grafici (da Flutter 3.47 Material è un pacchetto separato) |
| Stato | `provider` | ^6.1.5 | Gestione dello stato (sessione, feed, catalogo, avventure, tema) |
| Accesso | `google_sign_in` | ^7.2.0 | Login con Google |
| Rete | `http` | ^1.6.0 | Chiamate REST a JSONBin, Groq, Cloudinary, OpenStreetMap |
| Dati locali | `shared_preferences` | ^2.5.6 | Sessione, consensi, copia offline |
| Mappe | `flutter_map` + `latlong2` | ^8.3.2 / ^0.10.1 | Mappe OpenStreetMap senza chiave |
| GPS | `geolocator` | ^14.1.2 | Posizione |
| Bussola | `flutter_compass` | ^0.8.1 | Direzione del telefono |
| Giroscopio / accelerometro | `sensors_plus` | ^7.1.1 | Inclinazione (radar ↔ mappa) |
| Notifiche | `flutter_local_notifications` + `timezone` + `flutter_timezone` | 23.0.3 / ^0.11.2 / ^5.1.1 | Promemoria 2 giorni prima dell'avventura |
| Foto e video | `image_picker`, `video_player`, `path_provider`, `cached_network_image` | 1.2.4 / 2.14.1 / 2.1.5 / 4.0.7 | Galleria, fotocamera, riproduzione, cache |
| Guida audio | `flutter_tts` | ^4.2.5 | Sintesi vocale in italiano |
| Link | `url_launcher` | ^6.3.3 | Google Maps, iscrizioni |
| Utility | `uuid`, `intl` | ^4.6.0 | Identificativi, date |
| Font | Sora (titoli), Manrope (testi) | licenza OFL | Inclusi nell'APK, funzionano offline |

## 2. Servizi esterni

| Servizio | Uso | Chiave |
|---|---|---|
| **JSONBin.io** | Database: utenti, post, itinerari (e posti aggiunti, facoltativo) | Access Key con soli permessi Read e Update |
| **Groq** (modello `openai/gpt-oss-120b`) | Hashtag suggeriti e "Sintesi della Community" | Chiave gratuita. Llama 3 è stato ritirato dal piano gratuito il 16/08/2026 |
| **Google Cloud – Google Auth Platform** | Login Google | Client OAuth Android (pacchetto + SHA-1) e Web (ID nell'app) |
| **Cloudinary** | Caricamento foto e video | Upload preset *unsigned* `hub-me`, cloud `ozxk95zo` |
| **OpenStreetMap** | Tessere mappa (in scala di grigi), ricerca posti (Nominatim) | Nessuna |
| **Overpass API, OSRM** | Usati una sola volta per costruire i dati di linee e fermate ATM | Nessuna |
| **Wikimedia Commons** | Foto dei luoghi, con autore e licenza mostrati | Nessuna |
| **GitHub Actions** | Compilazione dell'APK | Secrets del repository |

Tutte le chiavi arrivano da `ENV_JSON` al momento della compilazione (`--dart-define-from-file`), non sono nel codice. Restano però estraibili dall'APK: dopo l'hackathon vanno **revocate**.

## 3. Architettura

```
lib/
├── core/        config (chiavi), costanti (territorio, categorie), tema, utility
├── models/      Interest, UserAccount, Post, Place, Event, Itinerary, Atm, Radar
├── services/    jsonbin, groq, media (Cloudinary), auth, location, notification,
│                atm (+ simulatore), sensor_radar (+ radar_math), place_search,
│                rewards, seed_data
├── providers/   session, feed, catalog, adventure, theme
├── widgets/     immagini, mappa, logo/icona, carosello, cuore di gradimento, guida audio
└── features/    auth, privacy, onboarding, home, feed, radar, events, places,
                 navigation, adventure, rewards, profile
assets/data/     places.json (54 posti), events.json, atm.json (24 linee)
```

Le schermate parlano solo con i service: per esempio il simulatore ATM implementa un'interfaccia (`AtmService`) che si può sostituire con le vere API ATM cambiando una riga in `main.dart`.

## 4. Funzionalità

**Accesso e privacy**
- Login Google; schermata iniziale con l'icona dell'app.
- Consenso esplicito (GDPR) con due caselle non preselezionate: informativa obbligatoria, sensori facoltativi e revocabili.
- Interessi: circa 100 in 9 gruppi, più quelli personali. Religioni e interessi scritti dall'utente restano solo sul telefono (art. 9 GDPR).
- Cancellazione dei dati dal profilo.

**Social**
- Feed con più foto e video per post (fino a 10), gradimento a cuore da 1 a 5 (tieni premuto e scorri), commenti, post privati, eliminazione dei propri post.
- Creazione post: galleria, fotocamera, posizione dal catalogo o dalla mappa, hashtag con AI, pulsante **Post ME**.
- Profilo pubblico (foto, nome, bio, post, email solo se resa pubblica), amici con post in cima al feed.
- Amministratore `albaxx.0021@gmail.com`: elimina qualsiasi post e "Pulisci demo".

**Radar Bussola (requisito dei sensori)**
- GPS + bussola + giroscopio: con il telefono verticale si vedono i luoghi davanti, inclinandolo si passa alla mappa.
- Filtro complementare: il giroscopio è rapido ma deriva, l'accelerometro lo corregge.
- Mostra al massimo le 8 fermate ATM più vicine, più tutti i luoghi ed eventi nel raggio.

**Territorio**
- 54 posti in circa 35 comuni e località (Eolie, Nebrodi, costa ionica e tirrenica), con categorie e vista mappa.
- Aggiunta di nuovi posti cercando su OpenStreetMap, con coordinate precise.
- Eventi: feste tradizionali a data fissa 2026–2027, filtro su 29 comuni e località, Tindari compresa.
- Navigazione: a piedi, auto (Google Maps) o autobus ATM con fermata più vicina, orario stimato, durata e mappa con i mezzi in movimento (simulati).

**Avventure e premi**
- Itinerari con date, promemoria, consigli in base agli interessi, tappe da spuntare, Ricordi (anche tappe non fatte, segnate con la X), "Rifai le tappe mancate".
- Pacchetto Turista: interessi scelti sul momento, percorso dalla propria posizione, salvabile come avventura.
- Premi: "Sono qui" verifica col GPS (entro 150 m) e sblocca codici a 3, 6 e 10 visite.

**Accessibilità e grafica**
- Guida audio nelle schede dei posti, modalità ipovedenti (contrasto alto, testi +30%), tema chiaro e scuro, scorrimento tra le sezioni, barra in basso con il Radar al centro.

## 5. Procedure eseguite

### 5.1 Ambiente di sviluppo (PC Windows)
1. Scaricati e verificati con SHA-256 **Flutter 3.50.1** (in `%USERPROFILE%\develop\flutter`) e installato **Git per Windows**.
2. **Smart App Control** di Windows blocca `impellerc.exe` di Flutter: sul PC non si può creare l'APK. Non è stato disattivato. Analisi e test funzionano con `flutter test --no-test-assets`.
3. Gradle ha scaricato in automatico NDK 28 e Android SDK 34.

### 5.2 Compilazione con GitHub Actions
1. Repository privato `albax-09/HUB-ME`; push dal terminale con accesso via browser (Git Credential Manager).
2. Il workflow `.github/workflows/build-apk.yml` esegue: Flutter → dipendenze (con cache) → `flutter analyze` e test → scrittura di chiavi e firma → `flutter build apk --release` → APK negli *Artifacts* (14 giorni) → cancellazione dei segreti.
3. Il lint Android in release è non bloccante, perché un suo controllo interno andava in errore su una libreria esterna.

### 5.3 Firma fissa
1. Script `tool/prepara_firma.ps1`: crea `Documenti\hub-me-firma\hubme.jks` (alias `hubme`), mostra lo SHA-1 e copia la chiave in base64 negli appunti.
2. SHA-1: `6C:BF:39:0D:DA:56:BC:AF:34:EC:E3:0B:E6:9D:7C:91:4C:01:C8:BD`.
3. **Conservare una copia della cartella**: senza, l'app installata non si può più aggiornare.

### 5.4 Secrets su GitHub (Settings → Secrets and variables → Actions)
- `KEYSTORE_BASE64`: la chiave in base64. Il valore deve iniziare con `MII`; incollare il comando invece del valore causa `base64: invalid input`.
- `KEYSTORE_PASSWORD`: la password scelta.
- `ENV_JSON`:
```json
{
  "JSONBIN_ACCESS_KEY": "...",
  "JSONBIN_USERS_BIN_ID": "...",
  "JSONBIN_POSTS_BIN_ID": "...",
  "JSONBIN_ITINERARIES_BIN_ID": "...",
  "JSONBIN_PLACES_BIN_ID": "(facoltativo)",
  "GROQ_API_KEY": "gsk_...",
  "GROQ_MODEL": "openai/gpt-oss-120b",
  "GOOGLE_SERVER_CLIENT_ID": "...apps.googleusercontent.com (client Web)",
  "CLOUDINARY_CLOUD_NAME": "ozxk95zo",
  "CLOUDINARY_UPLOAD_PRESET": "hub-me"
}
```
GitHub non mostra mai il valore salvato di un Secret: è normale che il modulo di modifica sia vuoto.

### 5.5 Configurazione dei servizi
- **JSONBin:** tre bin privati `{"users": []}`, `{"posts": []}`, `{"itineraries": []}` (più `{"places": []}` facoltativo) e Access Key Read + Update. Non usare la Master Key.
- **Groq:** chiave da console.groq.com/keys.
- **Google:** progetto `hub-me-515718`, schermata di consenso (Esterno), client **Android** (`it.hubme.hub_me` + SHA-1) e client **Web** (il suo ID va in `ENV_JSON`). Per farlo usare a tutti: *Pubblico → Pubblica app*.
- **Cloudinary:** preset *Unsigned*, cartella `hub-me`. API Key e Secret di Cloudinary non servono e non vanno nell'app.

### 5.6 Dati raccolti
- Coordinate dei posti: Nominatim (OpenStreetMap), con controlli manuali (es. Stromboli era stato confuso con un colle di Caronia).
- Linee ATM: percorsi da Overpass (OpenStreetMap); tratti mancanti ricostruiti su strada con OSRM; fermate reali vicino al percorso più fermate indicative ogni ~400 m, chiamate con la via. Orari simulati.
- Verifiche dal sito ATM: tram 28 sospeso per lavori, "Shuttle 100" = linea 1, linea 32 Villafranca–Museo–Cavallotti.
- Foto: Wikimedia Commons, con autore e licenza nel post.

### 5.7 Grafica
- Palette: blu dello Stretto con accenti viola; tema scuro predefinito ispirato ai template forniti.
- Icona: immagine fornita, convertita in icona Android classica e adattiva.
- Mappa: tessere OpenStreetMap filtrate in grigio (CARTO è stato scartato perché ora chiede una chiave).

## 6. Qualità
- `flutter analyze`: nessun problema.
- 51 test automatici: modelli, database (anche senza rete), Groq, ATM (il mezzo arriva alla fermata all'orario annunciato; verso Gravitelli c'è la linea 16), radar (deriva del giroscopio, passaggio per il Nord), sessione e consensi, feed, avventure, premi, ricerca posti, filtro Tindari, amici.

## 7. Limiti noti (da dire alla giuria)
- Orari e posizioni ATM sono simulati; i premi sono esempi da concordare con gli esercenti.
- Amministratore, post privati e verifica GPS sono controlli dell'app: chi possiede la chiave JSONBin potrebbe modificare i dati, e la posizione si può falsificare. In produzione servirebbe un server.
- JSONBin non ha transazioni: due scritture nello stesso istante da telefoni diversi possono sovrascriversi.
- Le chiavi nell'APK sono estraibili: tenere l'APK riservato e revocarle dopo l'hackathon.
- Solo Android: iOS richiede un Mac e un account Apple Developer.

## 8. Cronologia dei rilasci (commit su `main`)
1. Struttura, modelli e build APK
2. Service JSONBin, Groq, ATM e radar
3. Tema, login, privacy, onboarding, profilo
4. Feed, post con AI, Radar Bussola
5. Eventi, posti, ATM live, Programma Avventura
6. Interessi ampliati, Ricordi, tema scuro, verifica servizi
7. Icona, font, schermata iniziale
8. Build: cache e lint non bloccante
9. Grafica, 24 linee ATM, profilo, foto e video, gradimento
10. Mappa senza chiave, radar pulito, viola, più foto per post, swipe, senza Demo
11. Provincia, feste reali, posti OpenStreetMap, Pacchetto Turista, premi GPS
12. Profilo pubblico, amici, amministratore, guida audio, ipovedenti, nuova icona
