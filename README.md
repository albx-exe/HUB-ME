# Hub-ME

Social turistico georeferenziato di Messina e provincia (hackathon "Messina in Tasca").

## Architettura

Le schermate parlano con i service, mai direttamente con le API: così si può
sostituire una fonte dati (es. il simulatore ATM) senza toccare l'interfaccia.

```
lib/
├── main.dart
├── core/
│   ├── config/      chiavi API (fase 1)
│   ├── constants/   costanti (fase 1)
│   ├── utils/       lettura sicura del JSON (fase 1)
│   └── theme/       colori e tema (fase 3)
├── models/          modelli dati (fase 1)
├── services/        JSONBin, Groq, ATM, sensori (fase 2), notifiche (fase 5)
├── providers/       stato dell'app (fase 3)
├── widgets/         componenti condivisi (fase 3)
└── features/
    ├── auth/        login Google e demo (fase 3)
    ├── privacy/     consenso GDPR (fase 3)
    ├── onboarding/  interessi (fase 3)
    ├── feed/        feed e creazione post (fase 4)
    ├── radar/       Radar Bussola (fase 4)
    ├── events/      eventi (fase 5)
    ├── places/      schede luoghi e ATM (fase 5)
    └── adventure/   Programma Avventura (fase 5)
```

## Chiavi

1. Copia `env.example.json` in `env.json` (escluso da Git) e compila i valori.
2. **JSONBin.io**: crea tre bin con `{"users": []}`, `{"posts": []}` e
   `{"itineraries": []}`, poi una Access Key con soli permessi Read e Update.
3. **Groq**: crea una chiave gratuita su console.groq.com.
4. **Google**: in Google Cloud crea un client OAuth *Android* (pacchetto
   `it.hubme.hub_me` + SHA-1) e uno *Web*. In `GOOGLE_SERVER_CLIENT_ID` va l'ID
   del client **Web**.

Le chiavi restano estraibili dall'APK: revocale dopo l'hackathon.

## APK con GitHub Actions

Il workflow `.github/workflows/build-apk.yml` analizza, testa e compila a ogni
push su `main`. L'APK si scarica da *Actions → esecuzione → Artifacts*.

1. Crea su GitHub un repository **privato** e vuoto, e caricaci questa cartella
   come radice.
2. La prima compilazione funziona anche senza segreti, in modalità demo.
3. Su Windows esegui `powershell -ExecutionPolicy Bypass -File tool\prepara_firma.ps1`:
   crea la chiave di firma, mostra lo SHA-1 e copia il valore per GitHub.
4. In *Settings → Secrets and variables → Actions* aggiungi:
   - `ENV_JSON`: il contenuto di `env.json`
   - `KEYSTORE_BASE64`: `hubme.jks` codificato in base64
   - `KEYSTORE_PASSWORD`: la password scelta
5. Usa per Google lo SHA-1 mostrato dallo script. Nell'app, *Profilo → Verifica
   servizi* controlla JSONBin e Groq dal vivo.

## Foto e video (Cloudinary)

1. Crea un account gratuito su cloudinary.com e annota il **Cloud name**.
2. In *Settings → Upload → Upload presets* crea un preset **Unsigned**, con
   cartella `hub-me`, formati `jpg, png, webp, heic, mp4, mov` e dimensione
   massima 50 MB.
3. Aggiungi a `ENV_JSON` `CLOUDINARY_CLOUD_NAME` e `CLOUDINARY_UPLOAD_PRESET`.

In modalità Demo foto e video restano sul telefono e non serve Cloudinary.

## Comandi

```
flutter pub get
flutter test
flutter run --dart-define-from-file=env.json
flutter build apk --release --dart-define-from-file=env.json
```
