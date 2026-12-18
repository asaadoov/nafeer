# Nafeer — offline delivery pipeline demo

A tiny web app and a four-stage pipeline (TEST → BUILD → DEPLOY → VERIFY) that runs on your laptop when you `git push`. No internet needed on stage.

## How it works

```
git push production main
        │
        ▼
local bare repo  ──post-receive hook──▶  pipeline.sh
                                         1 TEST    docker build --target test   (pytest)
                                         2 BUILD   docker build --target release → nafeer:<commit>
                                         3 DEPLOY  start new version on :8081, health-check it,
                                                   then switch production (:8080) to it
                                         4 VERIFY  curl http://localhost:8080/healthz
```

Any failing step stops the pipeline, and production keeps running the previous version.

## Prerequisites (presenting laptop)

- Docker Desktop (or Docker Engine) running
- Git and Bash (on Windows: Git Bash or WSL)
- `curl`
- A browser

## One-time setup (the night before, with internet)

```bash
cp -r nafeer-demo ~/nafeer-demo   # it must not sit inside another Git repo
cd ~/nafeer-demo
./prewarm.sh                    # downloads the base image, caches all dependencies
./setup-local-remote.sh         # creates the "production" remote with the pipeline hook
git push production main        # first deploy → open https://nafeer.249x.si (fallback http://localhost:8080)
```

Then **turn Wi-Fi off** and run `git commit --allow-empty -m test && git push production main` to prove it works offline.

## Test it

```bash
./selftest.sh             # with internet: checks everything, about 30 seconds
./selftest.sh --offline   # with Wi-Fi OFF: proves it works without internet
```

The self-test runs the whole demo automatically in a throwaway copy, on ports 18080/18081, so it never touches your demo repo or the app on :8080. It checks the prerequisites, the first deploy, a code change going live with the commit ID as its version, a broken commit being stopped while production keeps the good version, and the fix redeploying. Every line says PASS or FAIL, and a FAIL tells you what to do.

Then do one manual dress rehearsal of the run sheet below, out loud, with the projector layout you'll use on stage.

## Live run sheet (about 6 minutes)

| Time | Do | Audience sees |
|---|---|---|
| 0:00 | Browser: `https://nafeer.249x.si` | "Hello from Nafeer", version `abc1234` |
| 0:30 | Editor: in `app.py` change `GREETING` to `"Hello DevFest Khartoum"`. Ask: *"How long until this is live?"* | — |
| 1:00 | `git commit -am "New greeting" && git push production main` | Four stages tick green in the terminal |
| 1:45 | Refresh the browser | New greeting, new version = the commit ID |
| 2:30 | `./break.sh` then ask: *"This commit breaks the health check. Will it reach production? Thumbs up or down."* | — |
| 3:00 | `git push production main` | TEST fails with the exact assertion; pipeline stops |
| 3:45 | Refresh the browser | Still the good version: production was protected |
| 4:30 | `./fix.sh && git push production main` | Green again |
| 5:00 | Map it back to the Three Ways | — |

Font tip: set the terminal and editor to at least 24 pt before going on stage.

## Fallbacks

1. **Docker won't start:** play the screen recording (record one full run of the table above during rehearsal).
2. **Recording won't play:** use the screenshots on the hidden backup slide after the demo slide.
3. **Something fails live:** say *"That's the Second Way: the pipeline just told us something."* Read the red output aloud, then switch to the recording.

## Reset between rehearsals

```bash
./reset.sh                      # removes the running containers
git log --oneline | head        # if you left a broken commit: ./fix.sh
```

## Files

| File | Purpose |
|---|---|
| `app.py` | The app: `/` shows the greeting and version, `/healthz` returns `{"status": "ok"}` |
| `test_app.py` | Three tests, including the health check that `break.sh` breaks |
| `Dockerfile` | `test` stage runs pytest; `release` stage is the image that gets deployed (non-root) |
| `pipeline.sh` | The four stages |
| `setup-local-remote.sh` | Creates the local "production" remote and its hook |
| `selftest.sh` | Automatic rehearsal check (PASS/FAIL), safe to run any time |
| `prewarm.sh`, `break.sh`, `fix.sh`, `reset.sh` | Helpers for the run sheet |
| `.github/workflows/pipeline.yml` | The same TEST → BUILD stages for GitHub Actions, for students to explore later |
