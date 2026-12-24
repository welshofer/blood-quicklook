# Blood Quick Look

Syntax-highlighted [Blood](https://github.com/anomalyco/blood) source previews
in macOS Finder. Select a `.blood` file and press **Space**.

The app includes a Quick Look extension and a small standalone viewer with a
**Choose Blood File...** button. It uses Blood's own syntax lexer, native
selectable text, horizontal scrolling, and system colors that adapt to
light/dark appearance. Your source is processed locally, never compiled or
executed, and never sent to a service.

## Requirements

| | Requirement |
| --- | --- |
| Mac | Apple silicon, macOS 15 or later |
| Build tools | Xcode with the macOS SDK and command-line tools selected |
| Compiler | `blood` on `PATH`; built and checked with Blood `0.0.20` |
| Git | Required to clone this repository and its pinned Blood submodule |

Blood is pre-alpha; newer compiler versions may require changes. Install the
compiler and its matching standard-library store using the
[Blood installation instructions](https://github.com/anomalyco/blood#readme)
or [official releases](https://github.com/anomalyco/blood/releases).
The built app does not require Blood, Xcode, Git, or an internet connection.

**Distribution status:** this repository currently provides source, not a
Developer ID-signed or notarized download. Build locally for your own Mac.
The build ad-hoc signs the app and extension; it does not change Gatekeeper
settings or request access to your Apple Developer account.

## Get the source

```sh
git clone --recurse-submodules https://github.com/welshofer/blood-quicklook.git
cd blood-quicklook
```

If you already cloned without submodules:

```sh
git submodule update --init --recursive
```

`vendor/blood` pins the public Blood revision containing the standard library
and `pkg/syntax` used by this app. Keep the pinned revision when reproducing a
build rather than checking out the dependency's latest branch.

Stage the two source packages into their expected workspace paths:

```sh
ditto vendor/blood/std std
ditto vendor/blood/pkg/syntax pkg/syntax
```

These are ignored local build inputs, not separately maintained copies.
Blood's package batch paths expect `std/` and `pkg/syntax/` at the workspace
root. Repeat staging if you restore or update the submodule. When intentionally
changing its revision, start with a fresh clone to avoid retaining removed
upstream files.

## Build

Run these commands from this repository's root:

```sh
blood --version
xcode-select -p
xcrun --sdk macosx --show-sdk-version
blood test editors/quicklook/highlight_tests.blood
blood run editors/quicklook/build.blood
```

If Xcode is installed but not selected, select it (administrator access
required; adjust the path if you installed it elsewhere):

```sh
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
```

The build produces:

```text
editors/quicklook/target/Blood Quick Look.app
└── Contents/PlugIns/BloodPreview.appex
```

It compiles the existing Blood lexer into a static library with a generated C
header, compiles the AppKit/Quick Look bindings, runs the native integration
tests, checks the property lists, and ad-hoc signs and verifies both bundles.
No Xcode project or third-party package manager is required.

## Install and enable

1. Quit any running copy of **Blood Quick Look**.
2. Move the built app to `~/Applications` or `/Applications`. Keep the extension
   inside the app; do not install the `.appex` separately.
3. Open **Blood Quick Look** once.
4. Open **System Settings > General > Login Items & Extensions > Quick Look**
   and enable **Blood Preview** if it is not already enabled. Labels can vary
   between macOS versions.
5. In Finder, select a `.blood` file and press **Space**.

For a first installation, these commands move and open the built app without
overwriting an existing installation:

```sh
mkdir -p "$HOME/Applications"
mv -n "editors/quicklook/target/Blood Quick Look.app" "$HOME/Applications/"
open "$HOME/Applications/Blood Quick Look.app"
```

If that destination already exists, `mv -n` leaves it unchanged. To update,
quit the app and replace the old app with the newly built copy in Finder.
You may need to enable the extension again.

The app declares `.blood` as a source-code content type and registers as an
alternate viewer, not your default editor.

## Preview limits

- Regular files containing valid UTF-8 text, including an optional UTF-8 BOM.
- At most **1 MiB** per file. Larger files report an error rather than showing
  incomplete source.
- Read-only preview; text can be selected and copied. Use your editor to make changes.

The app and extension are sandboxed with user-selected read-only file access.
The extension reads the file supplied by Quick Look and does not invoke the
Blood compiler.

## Troubleshooting

**Build cannot find Blood:** confirm `blood --version` works in the terminal
where you run the build. Follow the upstream install instructions to put the
compiler on `PATH`.

**Missing standard library, syntax package, or submodule:** run
`git submodule update --init --recursive` from the repository root, then run
the two `ditto` staging commands under **Get the source**.

**Missing macOS SDK or compiler:** install Xcode, open it to finish its initial
setup, and check `xcode-select -p` and
`xcrun --sdk macosx --show-sdk-version`.

**Finder shows an old preview or plain text:** confirm the app is in
Applications, open it once, enable **Blood Preview**, and close the preview
window. Then refresh Quick Look's provider cache:

```sh
qlmanage -r
```

Inspect registered Quick Look providers:

```sh
pluginkit -m -p com.apple.quicklook.preview
```

Look for `com.anomalyco.blood.quicklook.preview`. If multiple providers support
Blood files, their selection is controlled by macOS. Try **Choose Blood File...**
in the container app to distinguish a rendering issue from extension activation.
Launching the container app successfully alone does not verify Finder activation.

**macOS blocks an app downloaded from someone else:** this project does not
provide notarized binaries. Build from the reviewed source locally instead
of disabling Gatekeeper or removing quarantine attributes.

## Development

App sources and build tooling live in [`editors/quicklook`](editors/quicklook).
The Blood highlighter reuses `vendor/blood/pkg/syntax`; Objective-C is limited
to the native macOS host, UI, and integration tests.

```sh
blood test editors/quicklook/highlight_tests.blood
blood check editors/quicklook/
blood lint editors/quicklook/
blood run editors/quicklook/build.blood
```

The build runs native tests for the generated C ABI, source preservation,
Unicode/UTF-16 attribute offsets, UTF-8 BOM, empty files, malformed encoding,
the exact size boundary, oversized files, missing files, non-files, and
overlapping asynchronous preview requests.

Finder extension activation, system appearance changes, and installation
permissions still need interactive verification on the target Mac.

For distribution to other Macs, sign the extension and then its container app
with your Developer ID identity, use the appropriate entitlements and
provisioning for your team, and notarize and staple the distribution.
The current build only implements local ad-hoc signing; it is not a
distribution signing pipeline.

## Uninstall

Disable **Blood Preview** in System Settings, quit **Blood Quick Look**, and
move the installed app to Trash. If Finder retains its preview, close the
preview window and run `qlmanage -r`. Your `.blood` source files are unchanged.

## License and attribution

[MIT](LICENSE). The Blood standard library and syntax lexer are from
[Anomaly's Blood project](https://github.com/anomalyco/blood), pinned as a Git
submodule with its own license and notices. This is an independent companion
app, not an official Blood release.
