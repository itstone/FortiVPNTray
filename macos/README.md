# fortivpntray for macOS — Build and development

A macOS 13+ Apple Silicon application using SwiftUI and AppKit. The desktop executable is Swift. The standalone Rust `macos/helper/` crate supplies the privileged connection service, and the external openfortivpn executable supplies the VPN engine.

[Project overview](../README.md) · [Cross-platform design](../docs/designs/cross-platform-plan.md)

Author and maintainer: **itstone** · GitHub: [https://github.com/itstone](https://github.com/itstone).

## Install the VPN engine

The runtime requires both `openfortivpn` and the bundled connection helper. With [Homebrew](https://brew.sh) installed, run:

```bash
brew install openfortivpn
```

In the App, open **Settings → VPN Engine** to see installation status, copy the command, or choose **Install in Terminal…**. The shortcut opens the bundled installer in Terminal and runs Homebrew as your user; it does not install or upgrade anything automatically on launch. Finish in Terminal and click the VPN Engine **Refresh** button to verify the result. If Homebrew is missing, **Get Homebrew…** opens its official installation page. Install the separate helper in **Settings → Connection Helper** with administrator authorization once; daily connections need no administrator prompt.

The engine must be executable at `/opt/homebrew/bin/openfortivpn`. Homebrew installs its dependencies. Swift and Rust are only required to build the App.

## Build and run

Run the commands below from the repository root.

Requirements: Apple Command Line Tools (Swift 6+), Python 3, Rust (including `rust-docs` for runtime license notices), and `brew install openfortivpn`. Install missing Rust notices with `rustup component add rust-docs`.

```bash
macos/scripts/test.sh
cargo test --manifest-path macos/helper/Cargo.toml --locked
macos/scripts/build.sh
open macos/dist/fortivpntray.app
```

If needed, prefix the build commands with `DEVELOPER_DIR=/Library/Developer/CommandLineTools` to select that installed toolchain for this command only. You can also open `macos/Package.swift` in Xcode for editing and debugging. Use the build script for a complete app bundle containing the helper and icon.

Set `FORTIVPNTRAY_OUTPUT_DIR="$PWD/macos/dist/development"` when building to a separate bundle without replacing a running app. Quit the existing app before launching the new bundle.

The build produces an ad-hoc signed `.app` and `macos/dist/fortivpntray-macos-arm64.zip`; it is not a notarized distribution. Node/npm are not required. The Rust build compiles only the standalone helper package.

## Application behavior

- Closing the main window switches the app to Accessory mode: no running Dock icon, but the status item and VPN remain. Open it from the menu bar to restore the window and Dock icon. Minimize retains normal macOS behavior.
- Connection errors keep a hidden main window hidden. The tray offers a message-review action; opening the window displays the pending error.
- Quit disconnects the current session before exiting. A failed disconnect keeps the application open with an actionable error.
- Profiles, settings and Keychain passwords use `com.itstone.fortivpntray`.
- Run one fortivpntray instance at a time. Do not connect multiple VPN clients concurrently: the helper manages system PPP interfaces, DNS and routes.
- Settings has separate VPN engine setup and connection helper sections. Engine setup supports a copyable command, Terminal installation, Homebrew guidance and status refresh. Installation actions are disabled during a VPN session.
- Settings distinguishes missing, incomplete, unresponsive, ready and incompatible helper states. Install/removal shows progress and verifies the result. During a VPN session, changing the helper is disabled with an explicit explanation; Refresh remains available. Uninstall asks for confirmation and keeps profiles/passwords.
- The Helper is required for connections. Install/Repair in Settings uses `com.itstone.fortivpntray.helper` label and socket.
- Password and SAML profiles, realms, certificate pinning, explicit automatic certificate trust, debug logs, DNS fallback, current traffic rates and totals are supported. Extra arguments use one argument per line; credential/configuration/DNS overrides are rejected to retain application control.
- DNS supplied by the VPN takes precedence. If fallback is enabled and the VPN supplies no DNS servers, the captured system DNS servers are used.
- Logs in the UI are bounded and redact credentials and URLs. The private temporary log is removed on successful disconnect or detected process exit. No raw log export is provided.
- New profiles can be saved during a session without changing the active or selected profile. Existing profiles can be opened read-only during a session; editing and deletion remain disabled; malformed configuration is preserved and reported rather than silently replaced.
- The 400×560 single-column window shows a connection card, profile list, and Logs / Settings / About footer. Creating, editing or viewing a profile uses the entire content area, with a scrollable form and fixed navigation/actions; the connection card and footer return when the profile page closes. Password and SAML are side-by-side radio buttons. The connection card includes a 60-sample download/upload chart.
- The tray opens a graphical popover sharing the main connection card: profile, VPN IP, live duration, green/orange traffic history, rates and totals. Connected uses a green filled checkmark shield; disconnected uses an outline shield. Opening the tray preserves Accessory mode. Counters and charts observe the same model as the main window.

## Verification

Core tests cover executable dependency detection, profile/settings JSON, atomic persistence/error behavior, credential arguments, certificate validation, split DNS, fragmented log reads, log redaction, SAML detection and the real Unix-socket protocol against a local mock helper. They also create, update and delete a randomly named test Keychain item. They do not read existing user passwords, start a VPN or install privileged software.

Run an in-process AppKit integration check in a logged-in graphical session:

```bash
macos/dist/fortivpntray.app/Contents/MacOS/fortivpntray --smoke-test
```

This uses a temporary empty configuration, does not contact the helper, and checks actual window visibility, activation policy, shared tray telemetry, icon changes, popover sizing and close/reopen behavior. It also renders synthetic tray/settings screenshots to the temporary directory. It exits automatically. It does not substitute for visual QA or a real password/SAML gateway test.

Manual acceptance: add/edit/delete a test profile; verify a Keychain prompt if accessing credentials from the previously signed app; verify helper installation; connect with password and SAML; confirm corporate DNS resolution; close and reopen while connected; disconnect and quit; confirm network recovery after gateway loss and sleep/wake.

Architecture follows Apple's [NSHostingView](https://developer.apple.com/documentation/swiftui/nshostingview) and [NSApplication activation policy](https://developer.apple.com/documentation/appkit/nsapplication/activationpolicy-swift.enum/accessory) APIs.

## Open-source attribution and license notices

The App provides **About → Open Source & Licenses** and an **Open Source & Licenses…** application-menu item. It shows author itstone, the explicit GitHub address, external openfortivpn details and offline license documents. The brief UI inspiration acknowledgement is in the project's GitHub README; existing copyright notices remain in the license files.

[THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md) contains the project MIT text and every license/notice file from the locked macOS Helper dependency graph, including build dependencies and additional Unicode terms. After changing dependencies or project attribution, run:

```bash
python3 macos/scripts/generate-notices.py
python3 macos/scripts/generate-notices.py --check
```

`macos/scripts/build.sh` checks that this document is current, bundles it and `LICENSE`, and includes the build toolchain's `COPYRIGHT-library.html` as `Rust-Standard-Library-Notices.html` plus `RUST_TOOLCHAIN.txt`. The runtime document preserves the toolchain's full supplied texts and may include components for other platforms. The GPL VPN engine and Homebrew remain external installations.

## Language and appearance

Settings provides segmented **Language** (English / 简体中文) and **Appearance** (Dark / Light) controls. Both apply immediately to the main window, tray, application menus and app dialogs, and are saved in the existing settings file. Old settings default to English and Dark; changing preferences does not reconnect or change the selected VPN Profile.

App-owned interface text and prompts are translated centrally in `FortiVPNCore/Localization.swift`. Profile names, hosts, commands, URLs, raw VPN logs, system diagnostic details and license documents retain their original contents. No system-wide language or appearance settings are modified.

Implementation and validation records: [L10N-01](../docs/designs/l10n-01.md), [THEME-01](../docs/designs/theme-01.md).

Settings groups interface preferences, the VPN engine, the connection helper and connection options in separate sections. A reserved trailing gutter keeps overlay scrollbars away from controls; the Done button stays outside the scroll area. Action buttons use consistent native sizes, and explanations wrap below their related controls.

Settings previews (simulated state): [English / Dark](../docs/screenshots/settings.png), [简体中文 / Light](../docs/screenshots/settings-light.png), [scrolled helper and connection options](../docs/screenshots/settings-helper.png).
