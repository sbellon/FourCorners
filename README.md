# Venu 3 watch face

A minimal digital Connect IQ watch face for the Garmin Venu 3 (454×454 AMOLED):
time (following the watch's 12/24-hour setting), date (in the watch's language),
steps and battery. In low-power (always-on) mode it shows only a dimmed time.

## Develop

```sh
./wf          # build, start the simulator if needed, load the face
./wf build    # only compile bin/venu3-watchface.prg
./wf load     # load the last build into the running simulator
./wf run fr965   # same for another device (must be installed in the SDK manager)
```

`monkeydo` stays attached and shows `System.println()` output; Ctrl+C detaches.

The simulator's *Settings* and *Simulation* menus let you change the language,
12/24-hour time, battery level and activity data (steps), and switch on
"Sleep Mode" to see the low-power face.

The code is in `source/WatchFaceView.mc`; `onUpdate()` draws the whole face.
API reference: https://developer.garmin.com/connect-iq/api-docs/

## Install on the watch

Connect the watch by USB and copy `bin/venu3-watchface.prg` into `GARMIN/Apps`,
then select the face on the watch. Settings can't be changed through Garmin
Connect for faces installed this way.
