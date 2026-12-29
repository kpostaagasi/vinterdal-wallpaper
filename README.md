# Vinterdal live wallpaper

The frozen lake from [Vinterdal](https://github.com/realartsbro/hermes-vinterdal), running live on your Mac desktop, behind the icons.

![Night: a log house with lit windows on a frozen lake, a camp fire, lamps along the jetty, northern lights and a moon](media/night.png)

The scene, the pixel art and the engine are the work of [Arts Bro](https://github.com/realartsbro). Vinterdal is their theme for Hermes Desktop. This repository only adds a small macOS app that shows the scene as a wallpaper. It is not affiliated with Arts Bro or Nous Research.

![Noon: the same lake in daylight](media/noon.png)

## Install

There is no ready-made download yet, so you build it yourself. You need macOS 14 or later, the Xcode command line tools (`xcode-select --install`) and Python 3.

```sh
git clone https://github.com/kpostaagasi/vinterdal-wallpaper
cd vinterdal-wallpaper
./build.sh
mkdir -p ~/Applications && cp -R build/Vinterdal.app ~/Applications/
open ~/Applications/Vinterdal.app
```

On its first start the app adds itself to your login items. You can turn that off in its menu.

## What it does

- The sun, the moon and the light follow your clock. Your location is guessed from the time zone.
- The northern lights grow with the CPU load of your Mac. The fire, the lamps and the footprints are decoration here.
- The snowflake in the menu bar has pause, pause on battery, weather, open at login and quit. The menu is in English or Turkish.
- Your own wallpaper is not changed. Quit the app and it is back.

## Good to know

- **Load:** 17 to 20% of one CPU core and about 4% of the GPU on an M4 Pro at 3024 x 1964, not counting the system's own window compositing. The first version took 36% and 12%. `tools/measure.swift` is the script behind these numbers.
- **Picture rate:** 15 a second, half of that on battery. For a still picture on battery, turn on "Pause on battery" in the menu.
- **Rest:** it is written to pause when the desktop is covered, the screen is locked or asleep, or Low Power Mode is on, and to slow down on battery. The manual pause and the locked screen have been checked; the others have not.
- **Privacy:** the page is offline, and its content security policy blocks network requests.
- **Tested on** one Mac: M4 Pro, macOS 27.3, one display. Several displays are supported in the code but untested.
- With the system's Reduce Motion setting on, the picture stands still.

## Remove

Turn off "Open at login" in the menu, quit, and delete `~/Applications/Vinterdal.app`.

## How it is built

- `engine/`: unmodified files from hermes-vinterdal, commit `7f16e48`.
- `make_page.py`: packs them into one HTML page, with a few small patches made at build time. The main one keeps the canvas at the size of the pixel grid, about 600 x 400, and leaves the enlarging to the system.
- `main.swift`: one click-through window per display at desktop level, with a `WKWebView` inside.
- `tools/measure.swift`: CPU, energy, GPU time and wake-ups of the running app.

## Licence

[MIT](LICENSE). The notices of the original works are in [LICENSE-vinterdal](LICENSE-vinterdal) and [LICENSE-snowdrift](LICENSE-snowdrift).
