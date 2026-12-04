# Venu 3 watch face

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
./wf build    # only compile bin/venu3-watchface.prg
./wf load     # load the last build into the running simulator
./wf run fr965   # same for another device (must be installed in the SDK manager)
ICONS=lucide ./wf   # build with another icon set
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

The icons come from one of four open-source sets, chosen at build time with
`ICONS=material|tabler|lucide|phosphor` (default: material):

- [Tabler Icons](https://tabler.io/icons) (MIT)
- [Lucide](https://lucide.dev) (ISC)
- [Phosphor](https://phosphoricons.com) (MIT)
- [Material Symbols](https://fonts.google.com/icons) (Apache 2.0)

`icons/icons.tsv` maps each resource ID the code uses (`Rez.Drawables.HeartIcon`
and so on) to the icon's name in every set, so the code is the same for all
four. `tools/fetch-icons` downloads them into `icons/<set>/`, together with the
set's licence, and writes `icons/<set>.jungle`, which `./wf` adds to the build.

The battery icon is a series: each set has its own number of levels (Lucide 4,
Tabler and Phosphor 5, Material 8), listed comma-separated in the `Battery#Icon`
row; the face shows the level closest to the current charge.

The icons are downloaded in white (the resource compiler would turn the sets'
`currentColor` into black); the face tints them when drawing. They are cropped
to their visible width, so the gap to the text is the same for every icon;
for that `tools/fetch-icons` needs [uv](https://docs.astral.sh/uv/) and
[Inkscape](https://inkscape.org/):

```sh
tools/fetch-icons --color '#FFFFFF' --size 8   # defaults: white, 8 % of the screen
```

To add an icon, add a row to `icons/icons.tsv` with its name in all four sets
and run `tools/fetch-icons` again.

The weather widget's icons come from
[Weather Icons](https://erikflowers.github.io/weather-icons/) (SIL OFL 1.1),
the same for every set: `icons/weather.tsv` maps each of Garmin's 54 weather
conditions to the closest icon by day and by night, and to its color.
`tools/fetch-icons` downloads them into `icons/weather/`.

## Install on the watch

Build it with `./wf release` (without debug information, half the size), then
either open `bin/venu3-watchface.prg` on the phone with Gadgetbridge's
"FW/App installer" while the watch is connected, or copy it over USB (MTP)
into `GARMIN/Apps`. Then select the face on the watch. To update it, delete the
face on the watch first: installing over it via Gadgetbridge didn't take
effect. The last line of the face's settings menu shows which build is
installed. Settings can't be changed through Garmin
Connect for faces installed this way; use the face's settings menu on the
watch.
