# Security & Privacy Policy

## Local-First Security Posture

**Calyx** is designed from the ground up to keep your personal data under your control:

- **On-device storage**: All events, tasks, reminders, birthdays, countdowns, and days-since logs are stored locally in SQLite via Drift.
- **Zero telemetry**: Calyx contains no analytics, crash-reporting SDKs, ad networks, or background tracking.
- **Optional cloud sync**: Firebase Auth & Cloud Firestore sync are completely optional and **off by default**. Pure FOSS builds compiled without `android/app/google-services.json` omit Firebase initialization entirely.
- **Portable backups**: You can export and import your full schedule as JSON or `.ics` at any time.

## Supported Versions

| Version | Supported |
| --- | --- |
| `main` / latest release | Yes |
| Older releases | Best-effort |

## Reporting a Vulnerability

If you discover a security or privacy issue (for example, in Firestore security rules, local storage handling, permission checks, or backup import/export):

1. **Please do not open a public GitHub issue** with exploit details.
2. Use GitHub's **Private Vulnerability Reporting** ("Security" tab → "Report a vulnerability") if enabled on the repository, or contact the maintainer directly.
3. Include steps to reproduce, affected version/commit, and any suggested mitigation.

We aim to acknowledge reports within **72 hours** and ship a fix as quickly as possible.
