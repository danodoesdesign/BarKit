<p align="center">
  <a href="docs/hero.gif">
    <picture>
      <source media="(prefers-reduced-motion: no-preference)" srcset="docs/hero.gif">
      <img src="docs/hero.png" width="100%" alt="Rotary Preview detects a remote and two Sinden light guns respond to simulated button presses in Lightgun. Latte adjusts brightness, Ripcord ejects two drives and Fleet sends a URL to two devices.">
    </picture>
  </a>
</p>

# BarKit

BarKit is a SwiftUI toolkit for building macOS menu bar apps. The previews show simulated interactions in [Rotary](https://github.com/danodoesdesign/Rotary), [Lightgun](https://github.com/danodoesdesign/Lightgun), [Latte](https://github.com/danodoesdesign/Latte), [Ripcord](https://github.com/danodoesdesign/Ripcord) and [Fleet](https://github.com/danodoesdesign/Fleet).

## Features

- Build a menu from a header, controls, expandable settings and a footer.
- Show progress and keep the menu bar icon in sync with the latest action.
- Add global shortcuts, render previews and test with simulated devices.

## Run it yourself

Run the example app on macOS 26 or later with Xcode 26 or later. To use the library in your own app, add this folder as a local Swift package in Xcode and select `BarKit`.

```sh
sh scripts/build-local.sh
open build/BarKitExample.app
```

Global shortcuts are optional. Add `BarKitHotkeys` and grant Accessibility access only if your app uses them.

## Local development

Open `Package.swift` in Xcode or use Swift 6.2 or later. The example and component gallery live in `Examples`.

```sh
swift build
swift test --filter 'MenuBarStatusControllerTests|BrightnessPresetTests|GalleryCatalogueTests'
```

[MIT licence](LICENSE)
