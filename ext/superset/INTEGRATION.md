# Build the sViewer map chart into a Superset 6.1+ image

For whoever builds a Superset image (e.g. geOrchestra's `superset-core`): the chart
is compiled from source by Superset's own frontend build. No prebuilt bundle, no
extra tooling.

`superset-core` carries this repo as a git submodule, `vendor/sviewer`: each of its
branches pins the sViewer commit it ships (e.g. `6.1-georchestra` → `6.1-superset`).

Superset 4.x / 5.x use the dynamic plugin instead (`dist/`, README "Installation").

## Quick Setup: `integration.sh`

Steps 1 to 3 in one command, image build aside. The script must be run from the
submodule:

```text
superset-core/                 # e.g. georchestra/superset-core, branch 6.
  └── vendor/sviewer/            # this repo, git submodule
       └── ext/superset/integration.sh
```

```bash
git clone --recurse-submodules -b 6.1-georchestra https://github.com/georchestra/superset-core.git
cd superset-core
bash vendor/sviewer/ext/superset/integration.sh
make -f Makefile-geor docker-build IMAGE=<registry>/superset
```

- Already cloned without `--recurse-submodules`: `git submodule update --init` first,
  else `vendor/sviewer` is empty.
- Safe to run again: it replaces the plugin's `src/` and skips the registration when
  it is already there. It stops if `dev/superset-core.patch` does not apply (another
  Superset version): then do step 2 by hand and run it again.
- It changes the `superset-core` working tree (step 3: the image is built from it).
  These changes are not meant to be committed.
- `IMAGE` takes no tag: `Makefile-geor` tags it `:latest` and
  `:snapshot-<date>-<commit>`.
- Needs bash and git (Git Bash works on Windows) and Node.js with npx (Superset asks
  for Node 22; another version only prints an `EBADENGINE` warning). For the image,
  GNU make and Docker: on Windows, run `make` from WSL, with Docker Desktop's WSL
  integration on for that distro (Settings → Resources → WSL integration).

Steps 1 to 3 below are what the script does, by hand.

## 1. Copy two things

From the root of the Superset source tree:

```bash
SV=vendor/sviewer/ext/superset
P=superset-frontend/plugins/plugin-chart-sviewer

mkdir -p $P
cp -r $SV/src $P/src
cp $SV/superset-package.json $P/package.json
```

Copy **only** these. `ext/superset/package.json` and the jest, ESLint, babel,
webpack and TypeScript configs are this repo's own tooling: inside Superset's
npm workspace they clash with Superset's versions.

## 2. Register the chart (3 lines)

`superset-frontend/package.json`, in `dependencies`:

```json
"superset-plugin-chart-sviewer": "file:./plugins/plugin-chart-sviewer",
```

`superset-frontend/src/visualizations/presets/MainPreset.ts`:

```ts
import SviewerChartPlugin from 'superset-plugin-chart-sviewer';
// in the plugins list:
new SviewerChartPlugin().configure({ key: 'sviewer_map' }),
```

The key must be `sviewer_map`: saved charts use it. Same change as a patch, for
Superset 6.1 (`6.1-georchestra`): `git apply $SV/dev/superset-core.patch`.

## 3. Lock file and image

```bash
(cd superset-frontend && npm install --package-lock-only)   # adds the plugin to package-lock.json
make -f Makefile-geor docker-build IMAGE=<registry>/superset   # geOrchestra recipe
```

`--package-lock-only` writes the lock file without installing `node_modules`: the
image build runs `npm ci` itself, from `package.json` and `package-lock.json`. The
image is built from the working tree, plugin folder included: nothing needs to be
committed.

## 4. Superset configuration

- `TALISMAN_CONFIG` → `content_security_policy` → `frame-src`: list the origin of
  the sViewer the charts show (e.g. `https://example.org`), or the iframe is blocked.
- Instance that used the dynamic plugin: delete its `sviewer_map` entry (Settings,
  Plugins), else the chart is registered twice and the last one loaded wins. Remove
  `DYNAMIC_PLUGINS` from `FEATURE_FLAGS` if nothing else uses it.
- sViewer serves `ext/superset/extension.js` (loaded by the chart's iframe with
  `?ext=superset`): deploy a sViewer at least as recent as the plugin.

## 5. Check

- "New chart" lists **sViewer Map** ("Carte sViewer") with its thumbnail.
- Existing `sviewer_map` charts open unchanged.

## Update

New plugin version, `superset-core` maintainer: move the submodule to the head of
the branch set in `.gitmodules` (e.g. `6.1-superset`) and commit.

```bash
git submodule update --remote vendor/sviewer
git add vendor/sviewer
git commit -m "chore: bump sviewer"
```

New `superset-core` release, admin:

```bash
# drop the script's previous changes, else git pull may refuse to run
git checkout -- superset-frontend/package.json superset-frontend/package-lock.json \
                superset-frontend/src/visualizations/presets/MainPreset.ts
git pull --recurse-submodules
bash vendor/sviewer/ext/superset/integration.sh
make -f Makefile-geor docker-build IMAGE=<registry>/superset
```

`git pull` without `--recurse-submodules` keeps the old sViewer, silently. New
Superset version: after the same `git checkout --`, switch branch with
`git checkout --recurse-submodules <branch>` (e.g. `6.2-georchestra`), which pins
its own sViewer, then run the script and rebuild.

A change to `extension.js` only ships with sViewer: no image rebuild.
