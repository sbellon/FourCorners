# CLAUDE.md

A personal Connect IQ watch face for the Garmin Venu 3, written in Monkey C,
built with the Connect IQ SDK and tested in its simulator on Linux. It is
installed on the watch by copying the `.prg` over USB (no Connect IQ store).
`README.md` covers usage; this file adds what is needed to work on it.

## Layout

- `source/WatchFaceView.mc`: the face; `onUpdate(dc)` draws everything.
  `source/Widget.mc`: the widgets (icon + text: date, heart rate, steps,
  battery); the view keeps the enabled ones in a list with a corner each.
  Corners are around the time: left widgets start at the first inked pixel of
  the hours, right widgets end at the last inked pixel of the minutes, one row
  above and one below. The ink comes from a per-digit table of the time
  font's side bearings and digit height (taken from Yantramanav-Regular.ttf in
  `~/.Garmin/ConnectIQ/Fonts/`); redo it if `TIME_FONT` changes. The layout
  uses `TIME_FONT`, but the time is drawn `TIME_SCALE` % larger in the same
  typeface as a vector font (`Graphics.getVectorFont`, face
  `YantramanavRegular`, size measured in `onLayout`), so it sticks out beyond
  the widgets. `TIME_GAP` and `ROW_GAP` are the other tuning constants.
  `source/Settings.mc`: settings and the on-watch settings menu.
  `source/WatchFaceInput.mc`: touch input; a long press on a widget opens
  the app of its complication (`WatchFaceDelegate.onPress`, "touch and
  hold", API 4.2.0, then `Complications.exitTo`). Tested on the watch: heart rate and
  steps open their screens; `WEEKDAY_MONTHDAY` (date) only vibrated briefly
  and `BATTERY` did nothing (there is no other battery complication). The
  date widget uses `CALENDAR_EVENTS` for the long press only, which opens
  the calendar (tested). A plain tap (`onTap`) is
  only for watch-face config mode (API 5.1.0) and not on the Venu 3. In the
  simulator a long press (click and hold) on a widget closes the face and
  leaves the whole screen empty, with no error: the simulator has none of
  the watch's own apps to open. `./wf` brings the face back; what opens
  can only be checked on the watch.
  `source/WatchFaceApp.mc`: app entry (`WatchFaceApp`).
- `manifest.xml`: watch face, product `venu3` only, `minApiLevel` 4.0.0,
  languages eng/deu.
- `monkey.jungle`: base build file. `icons/<set>.jungle` is added on top of it
  (see Icons); a build with `monkey.jungle` alone fails for lack of icons.
- `resources/`: strings and the 70×70 launcher icon (an SVG; the Venu 3 wants
  70×70, other sizes give a warning). `resources/generated/build.xml` (not in
  git) is written by `./wf` on every build: the string `BuildVersion` (build
  time, git commit, `+` for uncommitted changes), shown as the last line of
  the settings menu to tell which build is on the watch. Builds without
  `./wf` fail for lack of it.
- `icons/`: icon sets, see below. `tools/fetch-icons` regenerates them.
- `tools/patch-simulator`: fixes the SDK simulator binary (see Simulator).
- `wf`: build/run script. `bin/` is build output (ignored by git).

## Commands

```sh
./wf                 # build, start simulator if needed, load the face (= ./wf run)
./wf build           # bin/venu3-watchface.prg (debug build)
./wf release         # the same without debug information (-r), for the watch
./wf sim | load | clean
./wf run fr965       # other device; must be installed via the SDK manager
ICONS=lucide ./wf    # icon set: material (default), tabler, lucide, phosphor
```

There are no tests. "Works" means: `./wf build` prints `BUILD SUCCESSFUL`
without warnings, and `./wf load` shows no runtime error. `monkeydo` (used by
`load`) never exits on its own: it stays attached and prints `System.println`
output and runtime errors. In scripts, run it with `timeout` and redirect to a
file (a pipe loses the output when `timeout` kills it); exit code 124 and no
`Error:` lines means the face is running, but only if the simulator is
healthy:

- Killing `monkeydo` can leave the `shell` it started connected to the
  simulator as an orphan (parent 1); find them with
  `ps -eo pid,ppid,args | grep 'bin/shell --transport'` and end them.
- After many loads killed this way, the simulator once got stuck: it logged
  `Signature check failed on file: VENU3-WATCHFACE` (although every build
  used the same key), then showed no face and ignored further loads, also
  the user's `./wf`, without any error in `monkeydo`'s output. Restarting the
  simulator fixed it. Its log is
  `/tmp/com.garmin.connectiq/GARMIN/APPS/LOGS/CIQ_LOG.YML`.
- So no output from a load proves nothing: check that log and ask the user
  to look; if the face is missing, have the simulator restarted.

## Toolchain facts

- SDK: the one in `~/.Garmin/ConnectIQ/current-sdk.cfg` (set by the SDK
  manager; currently 9.3.0). Devices live in `~/.Garmin/ConnectIQ/Devices/`;
  only `venu3` is installed. Docs: `<sdk>/doc/docs/` (e.g.
  `Core_Topics/Resources.html`, `Device_Reference/venu3.html`) and
  https://developer.garmin.com/connect-iq/api-docs/.
- Venu 3: 454×454 round AMOLED, 65536 colors, Connect IQ 5.2, watch face memory
  limit about 124 kB (shown in the simulator's status bar).
- Signing key: `~/.Garmin/ConnectIQ/developer_key.der` (+ `.pem`), created by
  `./wf` on first use. Keep it outside the repo; builds installed on the watch
  should always use the same key.
- Java (for `monkeyc`/`monkeydo`) is OpenJDK 25; it works.
- Jungle files: paths are relative to the jungle file's own folder (hence
  `base.resourcePath = ../resources;tabler` in `icons/tabler.jungle`). Later
  files given with `-f "a.jungle;b.jungle"` override settings of earlier ones,
  but overriding a *variable* used in an earlier file has no effect: override
  the setting itself. Device qualifiers in a jungle (`fenix3.excludeAnnotations
  = ...`) are errors unless that device is installed.
- Settings are app properties (`resources/settings/properties.xml`, read and
  written with `Application.Properties`). Faces installed via `.prg` can't be
  configured through Garmin Connect, so they are changed in an on-watch menu:
  `AppBase.getSettingsView()` returns the `Menu2` in `source/Settings.mc`,
  which the watch offers in its watch-face menu. Each change calls
  `WatchFaceApp.onSettingsChanged()`, which has the view recreate its widgets.
  Storing and applying is verified in the simulator; opening the menu there
  and on the watch is not yet. There is no `settings.xml` (the Garmin Connect
  form), so `monkeyc` writes no `bin/<name>-settings.json`; if one is added,
  `./wf load` passes it with `-a ...:GARMIN/Settings/<NAME>-settings.json`, and
  the simulator's App Settings Editor then needs a Garmin account login.
- Strings: `resources/strings/` (English) and `resources-deu/strings/` (German,
  picked up by the language qualifier even though the icon jungles override
  `base.resourcePath`; verified in the simulator, which runs in German).

## Simulator

The simulator binary of SDK 9.3.0 only runs after `tools/patch-simulator`
(already applied; the original is kept as `simulator.orig`). Every new SDK
version comes with a fresh, unpatched binary: run `tools/patch-simulator` after
an SDK update (it patches the SDK in `current-sdk.cfg`; running it twice is
harmless). Symptoms without it: `libwebkit2gtk-4.0.so.37: cannot open shared
object file`, or, after fixing only the libraries, a segfault in
`TT_New_Context` at startup. The script's docstring explains both fixes.

- The simulator listens on TCP port 1234 (on all interfaces); `wf` uses that
  port to detect whether it runs. `pgrep -x simulator` finds the process
  (`pgrep -f` patterns also match your own shell command line).
- The SDK's `shell` tool talks to the simulator:
  `<sdk>/bin/shell --transport=tcp --transport_args=127.0.0.1:1234`. Its
  "Protocol error reading" / "Socket Error" at the end of a piped session is
  just the session closing, not a failure.
- Do not take screenshots of the user's screen to check the face: raising the
  simulator window is unreliable (other windows end up in the capture) and
  disturbs the user. Ask the user to look, or render assets off-screen (below).

## Icons

Four open-source sets with identical resource IDs, so the code doesn't depend
on the set: Tabler (MIT), Lucide (ISC), Phosphor (MIT), Material Symbols
(Apache 2.0), pinned to the versions in `tools/fetch-icons` and downloaded from
jsDelivr. `icons/icons.tsv` maps resource ID → icon name per set; `fetch-icons`
writes `icons/<set>/` (SVGs, `drawables.xml`, a generated `IconSet.mc`,
`LICENSE`) and `icons/<set>.jungle`, which adds `icons/<set>` to both the
resource and the source path. The generated files are committed so builds work
offline; don't edit them by hand, change `icons.tsv` or the script and rerun it.

- Every row must exist in all four sets. Check names against the package file
  lists (`https://data.jsdelivr.com/v1/packages/npm/<pkg>@<version>?structure=flat`)
  before adding a row.
- Colors are baked in when downloading (`--color`, default white), because
  the resource compiler renders `currentColor` as black. Keep them white: the
  face tints them at runtime with `dc.drawBitmap2(..., {:tintColor => c})`
  (API 4.2.1, Venu 3 supported), each widget with its own color
  (`Widget.iconColor()`; the battery's depends on the charge). Tinting needs
  `automaticPalette="false"` (set by `fetch-icons`): with the default
  palette, `drawBitmap2` throws "Source must not use a color palette".
- `dithering="none"` is set because the default Floyd–Steinberg dithering
  makes thin outlines look dotted. Size: `--size` in % of the screen (default 8,
  i.e. 36 px on the Venu 3).
- Icon series: an ID with `#` (`Battery#Icon`) lists several icons per set,
  lowest level first, and the number may differ per set. `fetch-icons` creates
  `Battery0Icon`, `Battery1Icon`, ... and `IconSet.batteryIcons()` in
  `IconSet.mc` returning them in order, so the code never names the levels.
  Battery levels: Lucide 4 (0–3 bars), Tabler 5, Phosphor 5, Material 8
  (horizontal `battery_android_0`–`6` + `full`, matching the other sets). The
  face picks the nearest level (`round(charge × (n − 1) / 100)`); below 10 %
  the alert icon, while charging the charging icon. Verified for all four sets.
- Steps use footprints in all sets (Tabler: `footsteps`).
- `BluetoothOffIcon` shows while the phone is not connected. `GpsIcon`,
  `SleepIcon` and `BluetoothIcon` are available but not used (yet).
- To look at icons, render them off-screen, e.g.
  `inkscape icon.svg --export-type=png --export-width=48 --export-background=black
  --export-background-opacity=1 --export-filename=out.png` (no `rsvg-convert` here).

## Watch-face behavior to keep

- Time follows the watch's 12/24-hour setting (`DeviceSettings.is24Hour`);
  weekday/month names come from `Gregorian.info(..., FORMAT_MEDIUM)` and are in
  the watch's language. Keep it that way rather than hard-coding formats.
- Low-power (always-on) mode, between `onEnterSleep()` and `onExitSleep()`,
  draws only a dimmed time: AMOLED burn-in protection limits lit pixels.
- Bitmaps are loaded once in `initialize()`; mind the memory limit when adding
  more. Baseline (2026-12-03, all widgets, Material icons without palette):
  17.6 of 123.8 kB in the simulator's status bar.
- Heart rate, steps and battery come from the watch's built-in complications
  (`Toybox.Complications`, permission `ComplicationSubscriber`): the widgets
  subscribe and keep the last value sent; a change doesn't trigger a redraw.
  The date is formatted by `DateWidget` itself, because the date
  complications have fixed formats. The simulator sends values (and change
  notifications several times a second); steps stay at 0 there.

## Installing on the watch

Build with `./wf release` (about half the size of the debug build; crash logs
on the watch then show addresses only, mapped by the `.prg.debug.xml` of the
same build). Two ways onto the watch:

- Gadgetbridge (no Garmin Connect needed; works): open the `.prg` on the
  phone with Gadgetbridge's "FW/App installer" while the watch is connected.
  A first install makes the watch vibrate and report it. Installing a new
  build over an existing one did not take effect, although Gadgetbridge
  reported "Installed": delete the face on the watch first, then install.
  The build line at the end of the settings menu tells which build runs.
  Gadgetbridge can't remove apps (no app management).
- USB (not working yet): copy it to `GARMIN/Apps`. Out of the box the Venu 3 doesn't offer
  MTP: it enumerates as `091e:50a4` with one vendor-specific interface
  (class 255), so GVFS doesn't see it; the kernel's `garmin_gps` driver also
  grabs it briefly on connect. A USB mode setting on the watch (if it has
  one) may switch to MTP; unverified.

Crash logs are in `GARMIN/APPS/LOGS/CIQ_LOG.YML` on the watch (USB only).
