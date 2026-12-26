# CNT Desktop Client

**English** · [Türkçe](README.tr.md) · [Kurdî (Kurmancî)](README.ku.md)

**CNT** is an unofficial Flutter desktop client for **Yeolpumta (YPT)**.

> **Privacy Note:** The application normally displays user and group-owner names on screen; in the screenshots below, all names have been censored seamlessly to protect personal privacy and confidentiality.

---

## Screenshots

### Study Timer
![CNT Study Timer](docs/screenshots/timer.png)

### Daily Stats & Category Ranking
![CNT Daily Stats](docs/screenshots/stats.png)

### Study Groups (Browse, Search & Create)
![CNT Study Groups](docs/screenshots/groups.png)

### Member Details & Study History
![CNT Member Details](docs/screenshots/member_detail.png)

---

## Features

- **Account & Authentication**
  - Email + password sign in with local JWT auto-login (`shared_preferences`)
  - 3-step in-app account creation (email code verification, password policy check, 60-byte nickname, grouped category selection)
  - In-app password reset via email verification code
  - Permanent account deletion (`GET /user/unregister`) with confirmation dialog
- **Study Timer & Statistics**
  - Per-subject study timer start and stop with reliable local/server stop-pending recovery
  - Today's study time, max session, added time, per-subject breakdown, and daily category/countrywide rankings
- **Study Groups & Member Stats**
  - Browse, search, join, and leave groups
  - Support for password-protected groups and approval-required groups with dynamic join questions and group nickname rules
  - Create new groups with title validation, category, rules notice, goal hours, capacity, optional password, approval toggle, and custom join questions
  - View member live status, daily/weekly/monthly totals, monthly day-by-day history, and send nudges (`shake`)
- **Group Chat**
  - Text and photo messages, message replies, emoji reactions (add/remove), message deletion, and unread red-dot badges
- **Windows Desktop Integration**
  - System tray background mode on minimize/close
  - Optional launch at Windows startup
  - Desktop toast notifications for server notifications and unread group messages
  - Persistent local notification clearing and a unified **`(i)` Info & Settings** menu (contact email, TR/KU/EN language, background/tray settings, account deletion)
  - Multi-language UI: **English**, **Türkçe**, **Kurdî (Kurmancî)**

---

## Important Notice

- **CNT** is an **unofficial third-party client for Yeolpumta (YPT)** and is not affiliated with, sponsored by, or endorsed by Pallo Inc. or YPT rights holders.
- It is intended solely for personal account usage and communicates with `pi.tgclab.com` and `picf.tgclab.com`. API behavior may change without notice.
- Due to server-side technical limitations, you can send nudges to mobile users, but incoming mobile nudges rely on mobile FCM push notifications and are not delivered to desktop clients.
- Contact: `forcnt.clone414@slmail.me` (also available in the in-app `(i)` menu).

---

## Download (Windows)

Get the single-file Windows x64 installer (`CNT-Desktop-Setup.exe`) from [GitHub Releases](https://github.com/marigolf/CNT/releases/latest).

---

## Build & Test From Source

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build windows --release
```

Windows release output is generated at `build/windows/x64/runner/Release/`, and the Inno Setup script is located at `windows/installer/ypt_client.iss`.

## License

[MIT](LICENSE)
