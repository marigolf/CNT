# YPT Desktop Client


Unofficial Flutter desktop client, Flutter web demo, and Next.js landing page
for YPT / 열품타.


[Korean README](README_ko.md)


![YPT Desktop Client landing hero](landing/public/hero-dashboard.png)


## Important Notice


- This project is **unofficial** and is not affiliated with, sponsored by, or
  endorsed by YPT, Pallo Inc., or related rights holders.
- It is intended only for personal-account interop. It is not intended for
  manipulating another account, automation abuse, or study-time fabrication.
- The client talks to YPT's undocumented HTTPS API at `pi.tgclab.com`.
  Behavior can break without warning and may conflict with service terms.
- Email and password are used for the YPT login request. The login JWT is stored
  locally through `shared_preferences`.
- Also, I used Codex (GPT 5.5) for the document part, and got some advice from Claude AI on APK reverse engineering.


## What It Does


YPT Desktop Client lets you use core YPT study flows from a desktop-shaped
interface:


- Email login with local JWT auto-login
- Per-subject study timer start and stop
- Daily study time, subject totals, and category ranking
- Joined groups, browsable groups, and group member activity
- Flutter desktop build targets for Linux, Windows, and macOS
- Flutter web build mounted under the landing page at `/demo/`


## Download From GitHub Releases


Windows x64 build: [download the latest release](https://github.com/marigolf/Ypt/releases/latest).

[Download ypt-client-windows-x64.zip](https://github.com/marigolf/Ypt/releases/latest/download/ypt-client-windows-x64.zip)

1. Download and extract the ZIP.
2. Keep the extracted files together and run `ypt_client.exe`.
3. Sign in with your own YPT account.

This is an unsigned desktop build.


You may need libwebkit2gtk-4.1-0


## Build From Source


Run a Linux desktop development build:


```bash
flutter doctor
flutter pub get
flutter run -d linux
```


Build a Linux release locally:


```bash
flutter build linux --release
```


The Linux executable bundle is generated under:


```text
build/linux/x64/release/bundle/
```


Desktop builds should be produced on the matching host OS. For cross-platform
release assets, use the GitHub Actions workflow described below.


## Web Demo And Landing


The project has two web surfaces:


- `web/`: Flutter web target for the app demo
- `landing/`: static Next.js landing page


Run the landing page locally:


```bash
cd landing
npm ci
npm run dev
```


Build the static landing page:


```bash
cd landing
npm run build
```


Build the Flutter web demo manually:


```bash
flutter pub get
flutter build web --release --base-href /demo/
```


The GitHub Pages workflow builds both surfaces, copies `build/web/` into
`landing/out/demo/`, and deploys `landing/out`.


## GitHub Actions


### Pages Deploy


`.github/workflows/deploy-web.yml` runs on `main` when these areas change:


- `landing/**`
- `web/**`
- `lib/**`
- `pubspec.yaml`
- `pubspec.lock`
- the deploy workflow itself


The workflow builds `landing/` as a static Next.js export, builds the Flutter
web demo from the root `web/` target, copies `build/web/` into
`landing/out/demo/`, and deploys `landing/out/`.
