# 🎵 Mishraa (`com.mishraa.app`) — Flutter / Dart Edition

Spotify-style dark obsidian music streaming, offline vault & dual-deck DJ mixing app built with **Flutter 3.50 / Dart 3.14**, **`youtube_explode_dart`**, **`just_audio`**, **Firebase (`ms-dev-os-2026`)**, and **GitHub Releases In-App Auto-Updater**.

- **Download Live APK:** https://mmpoddas.github.io/Company/
- **Releases & Auto-Updates:** https://github.com/mmpoddas/Company/releases
- **Firebase Project:** `ms-dev-os-2026` (Spark Free Plan, Standard Firestore `asia-south1`)

## Key Features
- Full-length audio streaming via `youtube_explode_dart: ^3.1.0` + `just_audio`
- Offline M4A Download Vault with live progress & storage manager
- Dual-Deck DJ Mix Lab (Deck A/B equal-power crossfader, Auto-Mix Fade, Speed control)
- Firebase Email/Password Auth + Cloud Firestore sync (liked songs, playlists, theme)
- 4 selectable obsidian themes (`Crimson Rose`, `Spotify Emerald`, `Electric Purple`, `Ocean Cyan`)
- In-app GitHub Releases Auto-Updater (strict semver comparison + `MethodChannel` APK installer)
- Free LRCLIB lyrics lookup + device-local optional custom API key settings (zero secrets in git!)
