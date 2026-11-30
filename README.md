# fortivpntray

Author and maintainer: **itstone** · GitHub: [https://github.com/itstone](https://github.com/itstone).

A lightweight VPN tray client for connecting to company Fortinet VPN gateways. The available **macOS** app uses SwiftUI, AppKit and [openfortivpn](https://github.com/adrienverge/openfortivpn). A **Windows** client is planned; it is not implemented yet.

Connect with a password or SAML, close the window, and keep your VPN in the menu bar.

[macOS build details](macos/README.md) · [Windows plan](windows/README.md) · [Cross-platform design](docs/designs/cross-platform-plan.md) · [MIT license](LICENSE) · [Open-source notices](THIRD_PARTY_NOTICES.md)

## Platforms and repository layout

| Platform | Status | Directory |
| --- | --- | --- |
| macOS | Available: macOS 13+, Apple Silicon | [`macos/`](macos/README.md) |
| Windows | Planned: engine and gateway validation pending | [`windows/`](windows/README.md) |

The macOS Swift package, resources and scripts live in `macos/`; its Rust helper lives in `macos/helper/`. Shared design documents, release notes and screenshots remain in `docs/`. The usage, requirements and downloads below describe the available macOS app.

<p align="center">
  <img src="docs/screenshots/tray.png" width="360" alt="Connected menu bar popover with VPN address, connection duration, traffic chart and Disconnect button">
  <img src="docs/screenshots/settings.png" width="300" alt="Settings with segmented language and appearance controls and grouped openfortivpn dependency setup">
</p>

*Screenshots use simulated connection data.*

[Preview: 简体中文 · Light appearance](docs/screenshots/light.png)

## Features

- **Menu bar first:** closing the window removes the running Dock icon while the VPN stays connected. Reopen it from the menu bar.
- **Language and appearance:** switch between English / 简体中文 and dark / light themes in Settings. Preferences apply immediately and are saved.
- **Visible connection state:** a green filled checkmark shield when connected, an outline shield when disconnected, and distinct connecting/error icons.
- **Live traffic:** VPN IP, connection duration, download/upload rates, session totals and a two-minute traffic chart in both the window and tray popover.
- **Multiple profiles:** password and browser-based SAML authentication, optional realms and advanced arguments.
- **macOS Keychain:** saved passwords stay in Keychain, not in profile JSON files.
- **Certificate controls:** SHA256 certificate pins and a confirmation flow for untrusted gateways.
- **DNS fallback:** system DNS is used only when enabled and the VPN provides none.
- **Dependency setup:** Settings shows whether `openfortivpn` is installed, offers a copyable Homebrew command and an **Install in Terminal…** shortcut, and links to Homebrew when it is missing.
- **Helper management:** explicit installation/version status, verified install/removal feedback and administrator authorization.
- **Open-source acknowledgements:** a dedicated **Open Source & Licenses** page with project attribution, source links and offline third-party license texts.
- **Connection logs:** bounded logs with credential and URL redaction.

## Requirements

- **macOS 13 or later, Apple Silicon.** Intel builds are not currently supported.
- [Homebrew](https://brew.sh) and [openfortivpn](https://formulae.brew.sh/formula/openfortivpn) at `/opt/homebrew/bin/openfortivpn`.
- To build: **Swift 6+** via Xcode or Command Line Tools, plus Python 3 and a current stable [Rust toolchain](https://rustup.rs) with its `rust-docs` component (used to include the standard-library license notices).

```bash
brew install openfortivpn
```

## Download and install

Download the macOS archive from [GitHub Releases](https://github.com/itstone/FortiVPNTray/releases/latest), unzip it, and move the app to Applications. New builds use `fortivpntray-macos-arm64.zip` and `fortivpntray.app`; published releases through v0.2.3 retain the original `FortiVPNTray-native-arm64.zip` and `FortiVPNTray.app` names. The dependency installation shortcut described below is available in the current source and next build, and has not been published yet. The prebuilt app does not require Swift or Rust.

Releases include a `SHA256SUMS` file. To verify a download, place both files in the same directory and run:

```bash
shasum -a 256 -c SHA256SUMS
```

The app is ad-hoc signed, **not Apple-notarized**. macOS may require approval in **System Settings → Privacy & Security** before first launch. Download only from this repository's releases.

## Build and run

Clone this repository, then run from its root:

```bash
git clone https://github.com/itstone/FortiVPNTray.git fortivpntray
cd fortivpntray
macos/scripts/test.sh
cargo test --manifest-path macos/helper/Cargo.toml --locked
macos/scripts/build.sh
open macos/dist/fortivpntray.app
```

Build outputs:

- `macos/dist/fortivpntray.app`
- `macos/dist/fortivpntray-macos-arm64.zip`

The build script compiles the Swift client and Rust helper, bundles the icon and license, and applies a local **ad-hoc signature**. The app is **not Apple-notarized**. Node.js and npm are not required.

If the selected Xcode installation is unavailable, select an installed Command Line Tools toolchain for the command, for example:

```bash
DEVELOPER_DIR=/Library/Developer/CommandLineTools macos/scripts/build.sh
```

The [native CI workflow](.github/workflows/native.yml) tests and builds the Apple Silicon app and uploads its ZIP as a workflow artifact. Version tags publish the tested ZIP and SHA256 checksums to GitHub Releases. There is no Homebrew cask.

## First connection

1. Open **Settings**. Choose **Language** and **Appearance** if desired, then scroll to **VPN Engine**. If `openfortivpn` is missing and Homebrew is installed, choose **Install in Terminal…**, finish the installation there, then click the VPN Engine **Refresh** button. You can also copy and run `brew install openfortivpn` yourself. If Homebrew is missing, choose **Get Homebrew…** and follow the [official installation instructions](https://brew.sh) first. Homebrew manages the engine’s own dependencies.
2. In Settings, scroll to **Connection Helper**, choose **Install Helper…**, approve the macOS administrator prompt, and wait for **Installed and running**. The helper and VPN engine are separate requirements; daily connections do not require administrator approval once setup is complete.
3. Create a profile with the gateway host/port and select **Password** or **SAML**. For password authentication, save your username and password; SAML opens your browser when connecting.
4. Select the profile and click **Connect**. If asked to trust a certificate, verify its SHA256 fingerprint with your administrator.
5. Close the window to keep the VPN in the menu bar. Click the tray icon for statistics and **Disconnect**; **Open Window** restores the window and Dock icon.

**Quit** disconnects the active session before exiting. Repairing or uninstalling the helper requires disconnecting first; refreshing its status is available while connected. Uninstalling the helper preserves profiles and saved passwords.

## Architecture and data

| Component | Implementation |
| --- | --- |
| Desktop window and tray | SwiftUI + AppKit in `macos/` |
| Configuration, Keychain, logs and session control | Swift `FortiVPNCore` |
| Privileged connection service | Standalone Rust crate in `macos/helper/` |
| VPN protocol engine | External `openfortivpn` |

The helper runs with administrator privileges to manage the VPN process and network configuration. The helper executable is `openvpngui-helper`; the desktop client is Swift.

- App/configuration/Keychain identifier: `com.itstone.fortivpntray`.
- Helper service: `com.itstone.fortivpntray.helper`.
- Helper socket: `/var/run/fortivpntray-helper.sock`.
- Helper log: `/var/log/fortivpntray-helper.log`.

Run only one fortivpntray instance, and do not connect another VPN client concurrently: the helper manages system PPP interfaces, DNS and routes.

## Development and validation

Open `macos/Package.swift` in Xcode, or use the scripts above. Always use `macos/scripts/build.sh` when producing a complete app bundle with its helper.

An isolated UI smoke check is available in a logged-in macOS desktop session:

```bash
macos/dist/fortivpntray.app/Contents/MacOS/fortivpntray --smoke-test
```

It uses temporary configuration and simulated telemetry, checks window/tray/Dock behavior, and exits automatically without contacting the live helper. Core tests use a mock helper socket and a disposable Keychain item. They do not establish a real VPN connection.

Automated tests and builds do not replace testing against your password/SAML gateway, corporate DNS, sleep/wake behavior or macOS version. See [macos/README.md](macos/README.md) for validation details.

## Contributing

Bug reports and focused pull requests are welcome. Submit changes through a fork and pull request; all changes to this repository are reviewed and merged by the maintainer, **@itstone**. Include your macOS version, chip, authentication type, steps to reproduce and expected behavior. Remove credentials, SAML URLs/tokens, gateway addresses and other private details from logs before sharing them. Include relevant tests for behavior changes and describe what you tested manually.

## Credits and license

fortivpntray is authored and maintained by **[itstone](https://github.com/itstone)** and powered by the **[openfortivpn](https://github.com/adrienverge/openfortivpn)** engine by Adrien Vergé and contributors.

UI inspired by [OpenFortiVpn Connect](https://github.com/walcew/openfortivpn-connect) by Wallacy Santos Ferreira, rewritten in SwiftUI and AppKit.

This project's own code is licensed under the **[MIT License](LICENSE)**, with the original copyright retained. Third-party components retain their own licenses. The bundled macOS Helper dependency versions, source links and full license texts are recorded in **[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)**, including additional Unicode terms. The build checks this document against the locked dependency graph and bundles it alongside `LICENSE` and the Rust toolchain's full standard-library notices.

Open **About → Open Source & Licenses**, or **fortivpntray → Open Source & Licenses…** in the application menu, to view attribution and licenses. Project and Helper notices can be read inside the App offline; the bundled Rust standard-library document opens locally in your browser.

`openfortivpn` is installed separately through Homebrew and is not included in the App archive. It retains its [upstream GPL license](https://github.com/adrienverge/openfortivpn/blob/master/LICENSE) and [OpenSSL terms](https://github.com/adrienverge/openfortivpn/blob/master/LICENSE.OpenSSL). If a future release bundles a different engine or other dependencies, its inventory and distribution obligations must be reviewed for that exact release; this project's MIT license does not replace their terms.

This project is independent and is not affiliated with or endorsed by Fortinet, FortiClient, FortiGate or OpenVPN. Product names and trademarks belong to their respective owners.
