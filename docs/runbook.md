# Runbook: the free screen-map check on an Android app

The robot (`map=robot`) walks an app on an Android emulator, taps every control once, and writes down
the screens it reached. **It uses no model and costs nothing**: GitHub's runners are free for a public
repo, and this mode needs no API key, no subscription and no payment.

## Where things live

- **GitHub account:** `instinct-agent-testers` — Instinct's own account on `swf3a2@mail.instinct.com`.
  Never the user's account. To sign in: the vault entry `GitHub (Instinct agent account)`
  (`tools vault list`), or `gh auth login --web` and authorize as that account.
- **Repo:** https://github.com/instinct-agent-testers/mobile-agent-testers — public, made from
  [pierridotite/mobile-agent-testers](https://github.com/pierridotite/mobile-agent-testers).
- **Results key:** the private half is **not** in this repo and must never be committed. It lives in the
  private repo [instinct-agent-testers/testers-keys](https://github.com/instinct-agent-testers/testers-keys)
  (`private.pem` and `artifact-passphrase`), readable only by the `instinct-agent-testers` account. Copy it
  where `collect.sh` looks for it:

  ```bash
  git clone https://github.com/instinct-agent-testers/testers-keys.git /tmp/testers-keys
  mkdir -p ~/.mobile-agent-testers
  cp /tmp/testers-keys/private.pem ~/.mobile-agent-testers/instinct-agent-testers_mobile-agent-testers.pem
  chmod 600 ~/.mobile-agent-testers/*.pem
  ```

  If the pair is ever replaced: commit the new public half as `results_public.pem`, set a new
  `ARTIFACT_PASSPHRASE` secret, and accept that older runs can no longer be decrypted.

## 1. Put the APK in the repo

```bash
mkdir -p apps/<app> && cp /path/to/<app>.apk apps/<app>/<app>.apk
git add -A && git commit -m "Add <app> APK" && git push
```

## 2. Read the package id out of the APK

```bash
unzip -p apps/<app>/<app>.apk AndroidManifest.xml > /tmp/m.bin
strings -el /tmp/m.bin | grep -E '^[a-z]+\.[a-z0-9_.]+$' | head -3     # the first one is the package
```

## 3. Start the run

```bash
gh workflow run agent-testers.yml \
  -f app_dir=apps/<app> -f app_id=<package> \
  -f android_build=true -f apk_path=<app>.apk \
  -f android_personas=malik -f ios_personas=none -f web_personas=none -f map=robot
```

- `android_build=true` means "do not build, the APK in the repo is the app".
- `android_personas=malik` is a Pixel 7 on Android 14; the robot keeps that phone's settings (dark mode,
  text size). Any single Android persona from `personas.json` works; one is enough for a map.
- `ios_personas=none` and `web_personas=none`: the map is Android only.
- A run takes about 5 minutes: 1 for the setup, 4 for the emulator.

## 4. Read the results

```bash
gh run list --limit 3                       # find the run id
bash scripts/collect.sh <run_id>            # downloads the encrypted artifacts, decrypts them into runs/<run_id>/
```

`collect.sh` needs `gh` signed in, `openssl`, and the private key above. Then, in
`runs/<run_id>/<persona>/results/<persona>/`:

| File | What it says |
| --- | --- |
| `report.md` | The screens the robot found, in words, and what it did not open by design |
| `findings.json` | The same, machine readable (`"robot": true`) |
| `map-stats.json` | Screens, taps, starts, seconds. `"agent": null` confirms no model was used |
| `map-01/01.png`, `02.png`... | One screenshot per look, each with the accessibility tree next to it (`01.xml`) |

Without decrypting anything, the public run log also prints `map: N screens, M taps, K starts of the app`.

## What the robot does, and what it will not do

- It fills empty fields with test values, taps each control once, depth first, and comes back with Back.
- It never taps a control whose name says delete, pay, buy or sign out, leaves search fields empty, and
  does not scroll: anything below the fold stays unopened.
- It grants the app's Android permissions itself, but it cannot answer the app's **own** dialogs beyond
  tapping them like any other control.
- Screens are matched by their controls: two screens that share 60% or more of their controls count as one.
  An app made mostly of dialogs and overlays over one home screen therefore maps to few cards.
- A thin map is a finding, not a failure: it usually means the app's real content sits behind a permission
  prompt, a file picker or a login.

## Known snags

- **First paint is slow in an emulator.** `scripts/android/crawl.py` waits up to 2.5 minutes for a real
  control to appear before it starts (this fork raised the wait from 45 s: a WebView app stayed blank
  longer than that on a Nexus 5 / Android 11 image). If a map comes back with one empty screen, that wait
  is the first thing to look at.
- **`map=robot+agent` and `map=robot+haiku` cost money** (they call a model for the forms the robot could
  not pass). They need a Claude token or an `LLM_API_KEY` secret. Do not use them unless the user approved
  the spend.
