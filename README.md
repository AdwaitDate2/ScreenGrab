<img src="docs/icon.png" width="96" alt="ScreenGrab icon">

# ScreenGrab

A small Mac menu bar app that copies text from anywhere on your screen.

Press **⌘⇧2**, drag over an area just like taking a screenshot, and the text in it is on your clipboard.

- Uses the standard macOS crosshair: Space selects a window, Esc cancels
- Keeps columns and indentation, and puts tabs between table cells so they paste into spreadsheets
- Reads QR codes when there is no text in the selection
- Optional **Ignore Line Breaks** and **Open at Login** in the menu
- Works on your Mac with Apple's Vision framework. No network access; the screenshot is a temporary file, deleted right after it is read

## Install

Requires macOS 15 or later and Xcode.

```sh
git clone https://github.com/AdwaitDate2/ScreenGrab.git
cd ScreenGrab
./build.sh
cp -R build/ScreenGrab.app /Applications/
open /Applications/ScreenGrab.app
```

Then allow ScreenGrab in **System Settings → Privacy & Security → Screen & System Audio Recording** and reopen it.

`build.sh` signs with your Apple Development certificate if you have one. Without one it signs ad hoc, and macOS may ask for the permission again after each build.

If ⌘⇧2 seems to do nothing, check that no other app uses the same shortcut.

## Known limits

Code symbols are the weak spot: `->` often comes back as `>`, and a `}` alone on a line can be missed. Look-alikes such as `O`/`0` and `I`/`l`/`1` can be swapped, and very small text (about 9 pt) on non-Retina displays is less reliable.

## Development

```sh
APP=build/ScreenGrab.app/Contents/MacOS/ScreenGrab
$APP --ocr image.png                  # print the text in an image
swift tools/accuracy.swift $APP       # accuracy on generated test screens
swiftc -O tools/scenarios.swift -o build/scenarios && build/scenarios $APP   # languages, colors, tables, QR…
/usr/bin/log show --last 5m --predicate 'subsystem == "local.screengrab.app"'
```

## License

[MIT](LICENSE)
