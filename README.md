# Four Corners

A minimal digital Connect IQ watch face for the Garmin Venu 3 (454×454 AMOLED):
time (following the watch's 12/24-hour setting), status icons (phone not
connected, do not disturb) and four widgets around the time. In the face's
settings menu on the watch you pick which widget each corner shows (or none):
battery, date (in the watch's language), heart rate, steps, notifications,
weather, calories, floors climbed, pulse ox, respiration, altitude, stress or Body Battery.
The menu also switches the icons' colors and the bold hours. A long press on a widget opens the watch's own screen for it. In
low-power (always-on) mode it shows only a dimmed time.

## Develop

```sh
./wf          # build, start the simulator if needed, load the face
./wf build    # only compile bin/FourCorners.prg
./wf load     # load the last build into the running simulator
./wf run fr965   # same for another device (must be installed in the SDK manager)
```

`monkeydo` stays attached and shows `System.println()` output; Ctrl+C detaches.

If the simulator doesn't start (missing `libwebkit2gtk-4.0`, or a crash right
away), typically after installing a new SDK version, run `tools/patch-simulator`.

The simulator's *Settings* and *Simulation* menus let you change the language,
12/24-hour time, battery level and activity data (steps), and switch on
"Sleep Mode" to see the low-power face.

The code is in `source/`: `WatchFaceView.mc` draws the face (`onUpdate()`),
`Widget.mc` the values with their icons, `Settings.mc` has the settings menu.
API reference: https://developer.garmin.com/connect-iq/api-docs/

## Font

All text is set in [Titillium Web](https://fonts.google.com/specimen/Titillium+Web)
(SIL Open Font License, `resources/fonts/OFL.txt`): the hours bold, the
minutes and the widgets regular. Watches only take bitmap fonts, so
`tools/fetch-font` downloads the font and renders the needed characters into
`resources/fonts/`; it needs [uv](https://docs.astral.sh/uv/). The widgets'
font covers Western European languages only (ASCII and Latin-1 letters).

## Icons

The icons are [Material Symbols](https://fonts.google.com/icons) (outlined,
Apache 2.0). `icons/icons.tsv` maps each resource ID the code uses
(`Rez.Drawables.HeartIcon` and so on) to the icon's Material name;
`tools/fetch-icons` downloads them into `icons/material/`, together with the
licence.

The battery icon is a series: its 8 levels are listed comma-separated in the
`Battery#Icon` row; up to 5 % the face shows the alert icon, up to 10 % the
empty one, and above that the other levels in equal steps.

The icons are downloaded in white (the resource compiler would turn
`currentColor` into black); the face tints them when drawing. They are cropped
to their visible width, so the gap to the text is the same for every icon,
and the weather icons are scaled to a common visible height (their shapes
fill their canvas very differently);
for that `tools/fetch-icons` needs [uv](https://docs.astral.sh/uv/) and
[Inkscape](https://inkscape.org/):

```sh
tools/fetch-icons --color '#FFFFFF' --size 8   # defaults: white, 8 % of the screen
```

To add an icon, add a row to `icons/icons.tsv` with its Material name and run
`tools/fetch-icons` again.

The weather widget's icons come from
[Weather Icons](https://erikflowers.github.io/weather-icons/) (SIL OFL 1.1):
`icons/weather.tsv` maps each of Garmin's 54 weather
conditions to the closest icon by day and by night, and to its color.
`tools/fetch-icons` downloads them into `icons/weather/`.

## Install on the watch

Build it with `./wf release` (without debug information, half the size), then
either open `bin/FourCorners.prg` on the phone with Gadgetbridge's
"FW/App installer" while the watch is connected, or copy it over USB (MTP)
into `GARMIN/Apps`. Then select the face on the watch. To update it, delete the
face on the watch first: installing over it via Gadgetbridge didn't take
effect. The last line of the face's settings menu shows which build is
installed. Settings can't be changed through Garmin
Connect for faces installed this way; use the face's settings menu on the
watch.

## Licences

The code and everything else not listed here is under the MIT License
(`LICENSE`). The fonts and icons keep their own licences, with the licence
text next to them:

- `resources/fonts/`: Titillium Web (Accademia di Belle Arti di Urbino), SIL
  Open Font License 1.1 (`OFL.txt`); rendered to bitmap fonts by
  `tools/fetch-font`.
- `icons/material/`: Material Symbols (Google), Apache License 2.0
  (`LICENSE`); recolored and cropped by `tools/fetch-icons`, each SVG notes
  this in a comment.
- `icons/weather/`: Weather Icons (Erik Flowers), SIL Open Font License 1.1
  (`LICENSE`); recolored, cropped and scaled by `tools/fetch-icons`, each
  SVG notes this in a comment.
