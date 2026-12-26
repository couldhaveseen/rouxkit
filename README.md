# RouxKit

RouxKit is a macOS 13+ SwiftUI app. It detects Roblox apps using the current macOS bundle ID and a legacy ID; Windows Roblox and clients with a different bundle ID are not supported. Build the universal app with:

```sh
bash ./build.sh
```

The app icon and sidebar logo are generated from `Resources/RouxKitLogo.jpg`. The app icon leaves safe margins so its artwork fits inside macOS's rounded icon corners.

Global macro shortcuts are **Control-Option-F6** to record/stop, **Control-Option-F7** to play the latest macro, and **Control-Option-F8** to toggle auto-clicking. These avoid conflicts with macOS function-key and media-key behavior. Registration errors appear in the Macros tab.

The auto-clicker supports up to 1,000 clicks per second to avoid overloading macOS. Actual throughput depends on the system.

Available command-line options are `--help`, `--install`, `--uninstall`, and `--self-test`. The Cmds tab lists these and provides install, uninstall, and self-test actions. Install copies the app to `~/Applications`, replaces an older user install, and permanently removes an older RouxKit copy from `/Applications`. It refuses to overwrite a newer copy and opens the installed app after installation:

```sh
/Applications/RouxKit.app/Contents/MacOS/RouxKit --install
```

Uninstall closes Roblox when possible, restores Roblox `ClientAppSettings.json` files that RouxKit backed up (and removes files RouxKit created), then removes RouxKit from the current location, `~/Applications`, and `/Applications`, along with its local data. It reports if Roblox remains open; reopen Roblox after uninstalling. Run either command from the app executable, for example `./RouxKit.app/Contents/MacOS/RouxKit --uninstall` from the repository root.
