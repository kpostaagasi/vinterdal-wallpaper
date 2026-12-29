# Vinterdal live wallpaper

Runs the scene engine of [hermes-vinterdal](https://github.com/realartsbro/hermes-vinterdal) (Arts Bro, MIT; commit 7f16e48) as a live macOS desktop.

`./build.sh` on a Mac builds `build/Vinterdal.app`. It needs the Xcode command line tools and Python 3.

- `engine/`: unmodified upstream files.
- `make_page.py`: packs the engine into one offline page (its CSP blocks all network access).
- `main.swift`: one click-through window per display, at desktop level behind the icons.

It pauses when covered, locked, asleep or in Low Power Mode, and runs at half rate on battery.
Northern lights follow the CPU load of the Mac. Fire, lamps and footprints are decorative.
