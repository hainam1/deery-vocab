<div align="center">

# 🦌 Deery Vocab

**Take a photo, learn the words in it.**
A vocabulary app built with Flutter and Supabase. The web version is live; the phone version comes from the same code and is not in the stores yet.

[**Live app → deeryvocab.com**](https://deeryvocab.com)

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-3FCF8E?logo=supabase&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?logo=postgresql&logoColor=white)
![Deno](https://img.shields.io/badge/Edge_Functions-Deno-000000?logo=deno&logoColor=white)
![Cloudflare](https://img.shields.io/badge/Cloudflare-F38020?logo=cloudflare&logoColor=white)

<img src="docs/images/scan.png" width="23%" alt="A photo of a bowl of pho with a word label on each ingredient"> <img src="docs/images/my-words.png" width="23%" alt="List of saved words with pronunciation and meaning"> <img src="docs/images/home-games.png" width="23%" alt="Home screen with flashcards and word games"> <img src="docs/images/friends.png" width="23%" alt="Leaderboard and friends list">

</div>

## What it does

- **AI Scan.** A photo becomes labelled words with pronunciation, plural and meaning. The learner can ask for one topic, such as food or fruit.
- **My words.** Every scanned word is kept, searchable and grouped by topic, with audio.
- **Practice.** Flashcards, daily lessons on a learning map, and word games.
- **Live arena.** Two friends answer the same questions at the same time.
- **Friends, classes and chat.** Shared groups, translated and corrected messages, leaderboards.
- **Motivation.** Streaks, daily quests, coins, and a pet to dress up.

## How it is built

```mermaid
flowchart LR
  A[Flutter app<br/>web · Android · iOS] -->|static files| B[Cloudflare]
  A <-->|REST + Realtime| C[(Supabase<br/>PostgreSQL)]
  A -->|photo| D[Edge Functions<br/>Deno]
  D --> E[Vision model]
  D --> C
  A <--> F[(Local SQLite)]
```

| Area | Choice |
|---|---|
| App | Flutter, Riverpod, GoRouter |
| Backend | PostgreSQL with row level security, RPC functions, scheduled jobs |
| AI | Server-side vision calls with a daily limit per person and a backup model |
| Offline | Local SQLite copy of the library, synced when online |
| Web releases | Open pages move to a new version by themselves, without interrupting a lesson |

## In numbers

| | |
|---|---|
| Dart code in `lib/` | about 135,000 lines |
| Automated Flutter tests | 1,545 passing (26 Dec 2026) |
| Database migrations | 113 |
| Interface languages | Vietnamese, English |

## Run it

```bash
flutter pub get
flutter run -d chrome --web-port=3000
```

Tests: `flutter analyze` and `flutter test`. Setup for the backend, sign-in and releases is in the [development guide](docs/development.md) (Vietnamese).

More: [architecture](docs/architecture.md) · [design system](docs/design-system.md) · [scan feature](docs/scan-feature.md) · [database log](db_status.md)

## Team

Built by [hainam1](https://github.com/hainam1) (Đào Hải Nam) and [emtonny](https://github.com/emtonny), with AI coding assistants. The full commit history of both is kept in this repository.

<sub>Food photo in the first screenshot: "Bowl of Meatball pho" by SerraKnightz, <a href="https://creativecommons.org/licenses/by/4.0">CC BY 4.0</a>, via Wikimedia Commons. Names in the screenshots are demo accounts.</sub>
