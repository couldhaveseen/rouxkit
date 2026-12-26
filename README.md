# RouxKit

RouxKit is a macOS 13+ SwiftUI app. Build the universal app with:

```sh
bash ./build.sh
```

Global macro shortcuts are **Control-Option-F6** to record/stop, **Control-Option-F7** to play the latest macro, and **Control-Option-F8** to toggle auto-clicking. These avoid conflicts with macOS function-key and media-key behavior. Registration errors appear in the Macros tab.

The auto-clicker supports a requested rate from 1 to 20,000 clicks per second. Actual throughput depends on macOS and the hardware.

Available command-line options are `--help`, `--install`, `--uninstall`, and `--self-test`. The Cmds tab lists these and provides install, uninstall, and self-test actions. Install copies the app to `~/Applications`, replaces an older user install, and permanently removes an older RouxKit copy from `/Applications`. It refuses to overwrite a newer copy:

```sh
/Applications/RouxKit.app/Contents/MacOS/RouxKit --install
```

Uninstall closes Roblox when possible, restores Roblox `ClientAppSettings.json` files that RouxKit backed up (and removes files RouxKit created), then removes RouxKit from the current location, `~/Applications`, and `/Applications`, along with its local data. It reports if Roblox remains open; reopen Roblox after uninstalling. Run either command from the app executable, for example `./RouxKit.app/Contents/MacOS/RouxKit --uninstall` from the repository root.
