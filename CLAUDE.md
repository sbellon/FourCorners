# CLAUDE.md

Four Corners is a Connect IQ watch face in Monkey C for Garmin watches with a
round 454×454 AMOLED screen, developed on the Venu 3 and in the SDK's
simulator on Linux, and installed with Gadgetbridge. Behavior and usage are
documented in README.md; this file covers what matters when changing it.

## Commits

End AI-assisted commit messages with the trailer `Assisted-By: <model name>`
(e.g. `Assisted-By: Claude Fable 5`), without an email address. Do not use
`Co-Authored-By` trailers or `noreply@` addresses.

## Commands

```sh
./wf                 # build, start the simulator if needed, load the face (= ./wf run)
./wf build [DEVICE]  # bin/FourCorners.prg, debug build (default device: venu3)
./wf release [DEVICE] # without debug information, for the watch
./wf sim | load | clean
```

`./wf` also writes `resources/generated/build.xml` (not in git): the string
`BuildVersion` (build time, commit, `+` if dirty), the last line of the
settings menu, which tells which build is on the watch. Builds without `./wf`
fail for lack of it. The signing key is `~/.Garmin/ConnectIQ/developer_key.der`
(created by `./wf`); it stays outside the repository, and builds for the
watch always use the same one.

The generated assets are committed so that builds work offline; never edit
them by hand, change the input and rerun the generator (uv scripts):

- `tools/fetch-font`: `resources/fonts/` and `source/FontMetrics.mc`.
- `tools/fetch-icons` (needs Inkscape): `icons/material/` from
  `icons/icons.tsv`, `icons/weather/` from `icons/weather.tsv`.
- `tools/screenshots` (needs Xvfb and faketime): `docs/screenshots.png`,
  the README's image; see Verifying end to end.
- `tools/patch-simulator`: makes the SDK's simulator run on current Linux
  distributions; rerun it after every SDK update (its docstring explains
  the fixes; without it: missing `libwebkit2gtk-4.0.so.37`, or a segfault in
  `TT_New_Context`).

SDK docs: `<sdk>/doc/docs/` (the SDK path is in
`~/.Garmin/ConnectIQ/current-sdk.cfg`) and
https://developer.garmin.com/connect-iq/api-docs/.

## Architecture

- `source/WatchFaceView.mc`: `onUpdate(dc)` draws everything. The time is
  laid out on its ink (`source/FontMetrics.mc`): the gap between hours and
  minutes (`TIME_GAP`) stays centered, the outer edges move with the digits.
  The corners are one row above and one below the time (`ROW_GAP` from the
  digits' ink); their icons sit where the outer digits of "00 00" would be,
  outside, with the text towards the time.
- `source/Widget.mc`: a widget is an icon and a text. `ComplicationWidget`
  shows one complication's value (subclasses convert units in `number()`);
  battery, date and weather have their own classes.
- `source/WidgetCatalog.mc`: every widget a corner can show, with a stable
  number (stored in the settings `TopLeft`, ..., `BottomRight`; 0 = off), menu
  label and constructor. A new widget needs only a catalog entry, its strings
  and a Material icon; the menu and the face take it from there.
- `source/Settings.mc`: the settings (app properties,
  `resources/settings/properties.xml`) and the on-watch menu
  (`AppBase.getSettingsView()`). A face installed as `.prg` can't be
  configured in Garmin Connect, so there is no `settings.xml`. Every change
  calls `WatchFaceApp.onSettingsChanged()`, which recreates the widgets.
- `source/WatchFaceInput.mc`: a long press ("touch and hold",
  `WatchFaceDelegate.onPress`) opens the watch's own screen for the widget's
  complication (`Complications.exitTo`). A widget without such a screen
  returns null from `complication()`, and the press is ignored. Plain taps
  (`onTap`) only exist in watch-face config mode (API 5.1), which the Venu 3
  doesn't have.
- `manifest.xml`, `monkey.jungle`: products, languages (eng, deu), and the
  icon folders on the resource and source paths. Strings are in
  `resources/strings/` and `resources-deu/strings/`.

## Invariants

- Nothing hard-coded that the watch decides: 12/24 hours
  (`DeviceSettings.is24Hour`), weekday and month names
  (`Gregorian.info(..., FORMAT_MEDIUM)`, in the watch's language),
  temperature units. The date is formatted by `DateWidget`, because the date
  complications have fixed formats.
- Values come from the watch's complications (`Toybox.Complications`): the
  widgets subscribe and keep the last value; a change doesn't redraw. One
  the watch doesn't offer makes the widget show "--", never an error.
  Weather uses `CURRENT_WEATHER`, `CURRENT_TEMPERATURE` (always °C),
  `SUNRISE` and `SUNSET` (day or night icon; they follow the watch's
  position, not the weather's).
- A long press opens only the watch's own screens; no screens of our own.
- Low battery use: low-power (always-on) mode draws only a dimmed time.
  Garmin shuts the AMOLED screen off if more than 10 % of its pixels are lit
  (antialiased edges included): regular hours stay below (worst 8.4 %), bold
  hours exceed it 21 minutes a day in 24-hour mode (worst 08:08, 10.7 %).
- Memory: bitmaps are loaded once in `initialize()`, weather loads only the
  icon shown, and the bold font only when used. The limit is 128 kB; the face
  uses about 32 kB (simulator status bar).
- Supported devices: every round 454×454 device (all AMOLED, API 5.1 or
  newer, with touch); they share one code base without device-specific code.
  README.md ("Supported devices") lists the watches per device ID; keep it in
  step with `manifest.xml`. Launcher icons: 65 px in `resources/drawables/`,
  replaced per device in `resources-<device>/drawables/` (70: `venu3`,
  `approachs7047mm`; 60: `descentmk351mm`, `epix2pro51mm`; see `launcherIcon`
  in the device's `compiler.json`); other sizes give a build warning.
- Licences: MIT for the code. Fonts (OFL) and icons (Apache 2.0, OFL) keep
  their licences, with the licence file next to them and an entry in
  README.md ("Licences"); never relicense them. Every generated SVG starts
  with a comment naming the original and what was changed.

### Fonts

All text is Titillium Web: hours Bold (Regular if the setting `BoldHours`
is off), minutes Regular, widgets' text Regular (ASCII, `°`, Latin-1; no
Cyrillic, Greek or Asian glyphs). Its digits are tabular, so the time keeps
its width. Watches take only BMFont bitmap fonts at one size; antialiasing
needs an 8-bit grayscale page and `alphaChnl=1 redChnl=0 greenChnl=0
blueChnl=0` (an RGBA page compiles but looks stair-stepped). Measure ink on
rendered pixels: Pillow's `getbbox` gives the advance box, not the ink.

### Icons

Material Symbols only (outlined, weight 400, version pinned in
`fetch-icons`); check a name in the package's file list before adding a row
to `icons.tsv`. Weather icons: Weather Icons, one row per
`Weather.CONDITION_*` code (0–53, in order; checked) with the day icon, the
night icon and the tint.

- Icons are white and tinted at runtime (`dc.drawBitmap2` with
  `:tintColor`, API 4.2.1; color from `Widget.iconColor()`). That needs
  `automaticPalette="false"` (else "Source must not use a color palette");
  `dithering="none"` keeps thin outlines solid. The compiler renders
  `currentColor` as black, so colors are baked in.
- Height 8 % of the screen (36 px). Every icon is cropped horizontally to its
  ink, so `Widget.ICON_GAP` (12) and the status icons' gap (14) are ink to
  ink; the text's blank sides come from `FontMetrics.TEXT_LEFT`/`TEXT_RIGHT`.
- Weather icons are cropped on all sides and scaled to a common ink height
  (78 % of the box; at most 105 % wide, at most 1.6 × enlarged), centered in
  the full icon height so rows line up. A day icon that is its night shape
  plus a sun keeps the night icon's scale (rays reach outwards) unless listed
  in `WEATHER_OWN_SCALE`; one too tall is scaled down, never cropped. The
  widest (`day-cloudy`, 46 px) stays inside the round screen and clear of the
  neighbouring text.
- Icon series: `Battery#Icon` in `icons.tsv` becomes `Battery0Icon`, ... and
  `IconSet.batteryIcons()`, so the code never names levels. Battery: alert
  icon up to 5 %, empty up to 10 % (red), then levels in equal steps (yellow
  up to 50 %, green above), charging icon while charging.
- To look at icons, render them off-screen: `inkscape icon.svg
  --export-type=png --export-width=48 --export-background=black
  --export-background-opacity=1 --export-filename=out.png`.

## Verifying end to end

There are no tests. A change works when `./wf build` prints `BUILD
SUCCESSFUL` without warnings (for another device too, e.g. `./wf build
fr965`, if the change concerns devices), and the face loads without a
runtime error.

- `./wf load` runs `monkeydo`, which never exits: it prints `System.println`
  output and runtime errors. In scripts, run it with `timeout` and redirect to
  a file (a pipe loses the output); exit code 124 without `Error:` lines
  means it runs. Silence alone proves nothing: also check the simulator's
  log (`/tmp/com.garmin.connectiq/GARMIN/APPS/LOGS/CIQ_LOG.YML`), and ask
  the user to look. After many killed loads the simulator once ignored all
  further loads (`Signature check failed`); restarting it helped. A killed
  `monkeydo` can leave its `bin/shell --transport` child behind; end those.
- Don't take screenshots of the user's screen. Look at the face with
  `tools/screenshots` (rerun it when the look changes and check the image
  before committing; its `SHOTS` list defines the pictures) or a script on
  the same base: it runs each simulator in its own Xvfb with its own `HOME`
  (its `simulator.ini`: language, 12/24 h, battery, notifications, position)
  and `TMPDIR`, the time from `faketime`, and the face settings from a build
  with other defaults in `properties.xml` (a running simulator keeps an
  app's properties across loads, and loads a `.prg` only under the app's
  name). It finds its simulator's port with `ss` and loads through a wrapper
  of the SDK's `shell`, because the simulator takes the first free port from
  1234 and `monkeydo` loads into the first that answers. Steps, calories and
  floors are 0 there: only the simulator's menus set them, which don't
  script reliably on Xvfb.
- `pgrep -x simulator` finds the simulator; `pgrep -f` patterns also match
  your own command line.
- A long press in the simulator closes the face and leaves the screen empty
  (it has none of the watch's screens); `./wf` brings it back. What opens is
  only visible on the watch.

Tested on the Venu 3 itself: the face, the settings menu, and the long
press of every widget that has one (the date opens the calendar; battery
and altitude have none, the watch opens nothing for them). Not yet tested
on a watch: the always-on 10 % rule with bold hours, every device other
than the Venu 3 (built and loaded in the simulator only), and installing
over USB.

## Installing on the watch

Gadgetbridge's "FW/App installer" with `bin/FourCorners.prg` from
`./wf release` works. Installing over an existing build reports success but
changes nothing: delete the face on the watch first. Crash logs of release
builds show addresses only, mapped by the same build's `.prg.debug.xml`;
they are in `GARMIN/APPS/LOGS/CIQ_LOG.YML` on the watch, which needs USB.
Over USB the Venu 3 doesn't offer MTP (it shows up as `091e:50a4`, one
vendor-specific interface), so copying to `GARMIN/Apps` doesn't work yet.
