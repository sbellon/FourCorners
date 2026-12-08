# Four Corners

A minimal digital Connect IQ watch face for Garmin watches with a 454×454
AMOLED screen (see [Supported devices](#supported-devices)):
time (following the watch's 12/24-hour setting), status icons (phone not
connected, do not disturb) and four widgets around the time. In the face's
settings menu on the watch you pick which widget each corner shows (or none):
battery, date (in the watch's language), heart rate, steps, notifications,
weather, calories, floors climbed, pulse ox, respiration, altitude, stress or Body Battery.
The menu also switches the icons' colors and the bold hours. A long press on a widget opens the watch's own screen for it. In
low-power (always-on) mode it shows only a dimmed time.

![Four Corners in the simulator: monochrome icons; weather, notifications,
Body Battery and stress; Pulse Ox, respiration, heart rate and altitude;
12-hour time with regular hours](docs/screenshots.png)

## Supported devices

Every watch with a round 454×454 AMOLED screen and Connect IQ 5.1 or newer;
all of them have a touchscreen, so the long press works everywhere. The
build for each is a separate `.prg` (`./wf release <device>`):

| Device ID         | Watches                                                      |
|-------------------|--------------------------------------------------------------|
| `venu3`           | Venu 3                                                       |
| `venu445mm`       | Venu 4 45mm, D2 Air X15                                      |
| `fr57047mm`       | Forerunner 570 47mm                                          |
| `fr965`           | Forerunner 965                                               |
| `fr970`           | Forerunner 970                                               |
| `epix2pro51mm`    | epix Pro (Gen 2) 51mm, D2 Mach 1 Pro, tactix 7 AMOLED Edition |
| `fenix847mm`      | fēnix 8 47mm / 51mm, tactix 8 47mm / 51mm, quatix 8 47mm / 51mm |
| `fenix8pro47mm`   | fēnix 8 Pro 47mm / 51mm / MicroLED, quatix 8 Pro 47mm / 51mm |
| `fenix947mm`      | fēnix 9 47mm / 51mm                                          |
| `fenix9pro47mm`   | fēnix 9 Pro 47mm                                             |
| `marq3`           | MARQ (Gen 3) Athlete, Adventurer, Aviator, Commander, Golfer, Diver |
| `d2mach2`         | D2 Mach 2                                                    |
| `d2mach2pro`      | D2 Mach 2 Pro                                                |
| `descentmk351mm`  | Descent Mk3i 51mm                                            |
| `approachs7047mm` | Approach S70 47mm                                            |
| `approachs7247mm` | Approach S72 47mm                                            |

Only the Venu 3 has been tried on a real watch; the others build and run in
the simulator. A widget whose value a watch doesn't offer shows "--".

## Getting started

The face is built on a computer with Garmin's Connect IQ SDK and then copied
to the watch; it is not in Garmin's Connect IQ Store. Everything here was
tested on Linux (Debian). The SDK also runs on macOS and Windows, but the
build script `./wf` and the tools in `tools/` are bash and Python scripts
tested on Linux only.

### 1. Install the basics

- [Git](https://git-scm.com/), bash and OpenSSL (`./wf` uses OpenSSL to
  create your signing key); on Linux these are usually already there.
- A Java runtime, which the SDK's compiler needs, e.g.
  [OpenJDK](https://adoptium.net/) (tested with version 25). On Debian or
  Ubuntu: `sudo apt install default-jdk`.

### 2. Get a Garmin account and the Connect IQ SDK

1. Create a free [Garmin account](https://www.garmin.com/) if you have none;
   the SDK Manager asks you to sign in before it downloads anything.
2. Download the **Connect IQ SDK Manager** from
   [developer.garmin.com/connect-iq/sdk](https://developer.garmin.com/connect-iq/sdk/),
   unpack it and start `bin/sdkmanager`. Accept the licence and sign in.
3. In its **SDK** tab, download the current SDK (tested: 9.3.0) and make it
   the active one. `./wf` uses whichever SDK is active.
4. In its **Devices** tab, download your watch (see
   [Supported devices](#supported-devices); `./wf` uses `venu3` unless you
   name another, e.g. `./wf run fr965`).

The SDK Manager keeps everything in `~/.Garmin/ConnectIQ/`.

### 3. Make the simulator run (Linux)

The simulator in SDK 9.3.0 was built for older Linux systems and doesn't
start on current ones (missing `libwebkit2gtk-4.0`, or a crash right away).
`tools/patch-simulator` fixes the binary of the active SDK (it keeps the
original as `simulator.orig`); run it once after every SDK download. It
needs WebKitGTK 4.1, `patchelf` and the binutils; on Debian or Ubuntu:

```sh
sudo apt install libwebkit2gtk-4.1-0 patchelf binutils
tools/patch-simulator
```

### 4. Build and run

```sh
git clone https://github.com/sbellon/FourCorners.git
cd FourCorners
./wf
```

This builds the face, starts the simulator and shows the face in it. The
first build creates your signing key, `~/.Garmin/ConnectIQ/developer_key.der`
(and `.pem`): keep it and don't share it; every build is signed with it.

To change the fonts or icons you'd also need [uv](https://docs.astral.sh/uv/)
and [Inkscape](https://inkscape.org/) (see Font and Icons below); for
building, the generated files in the repository are enough.

### 5. Put it on the watch

See [Install on the watch](#install-on-the-watch) below.

## Develop

```sh
./wf          # build, start the simulator if needed, load the face
./wf build    # only compile bin/FourCorners.prg
./wf load     # load the last build into the running simulator
./wf run fr965   # same for another device (must be installed in the SDK manager)
```

`monkeydo` stays attached and shows `System.println()` output; Ctrl+C detaches.

If the simulator doesn't start (missing `libwebkit2gtk-4.0`, or a crash right
away), typically after installing a new SDK version, run `tools/patch-simulator`
(see [Getting started](#3-make-the-simulator-run-linux)).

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

Build it with `./wf release <device>` (without debug information, half the
size; the device ID from [Supported devices](#supported-devices), `venu3` if
left out). The result is `bin/FourCorners.prg`. Ways to get it onto the watch:

- [Gadgetbridge](https://gadgetbridge.org/) (Android, free, from
  [F-Droid](https://f-droid.org/packages/nodomain.freeyourgadget.gadgetbridge/)):
  copy the `.prg` to the phone and open it with Gadgetbridge's "FW/App
  installer" while the watch is connected. This is how the face is tested.
  Note that Gadgetbridge replaces Garmin Connect: the watch is paired with
  Gadgetbridge instead (see Gadgetbridge's
  [Garmin page](https://gadgetbridge.org/gadgets/wearables/garmin/)).
- USB: Garmin watches take `.prg` files copied into `GARMIN/Apps` on the
  watch's storage. The Venu 3 didn't show up as a drive on Linux in our
  tests, so this is untested.

Then select the face on the watch, in the watch-face menu (long press on the
current face). To update it, delete the face on the watch first: installing over it
via Gadgetbridge didn't take effect. The last line of the face's settings
menu shows which build is installed. Settings can't be changed through Garmin
Connect for faces installed this way; use the face's settings menu on the
watch, which the watch offers for "Four Corners" in its watch-face menu.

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
