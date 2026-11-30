import SwiftUI
import AppKit
import FortiVPNCore

private enum Appearance {
    static let secondary = Color.secondary
    static let border = Color.primary.opacity(0.10)
    private static func adaptive(dark: NSColor, light: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
    static let blue = adaptive(dark: NSColor(srgbRed: 0.23, green: 0.51, blue: 0.96, alpha: 1),
                               light: NSColor(srgbRed: 0.10, green: 0.33, blue: 0.75, alpha: 1))
    static let download = adaptive(dark: .systemGreen, light: NSColor(srgbRed: 0.12, green: 0.48, blue: 0.24, alpha: 1))
    static let upload = adaptive(dark: .systemOrange, light: NSColor(srgbRed: 0.66, green: 0.32, blue: 0.04, alpha: 1))
    static let disconnect = adaptive(dark: NSColor.systemRed.withAlphaComponent(0.8),
                                    light: NSColor(srgbRed: 0.78, green: 0.16, blue: 0.18, alpha: 1))
    static func shade(_ opacity: Double) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor.black.withAlphaComponent(opacity * (dark ? 1 : 0.08))
        })
    }
    static let logBackground = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(white: 0.09, alpha: 0.98) : .windowBackgroundColor
    })
}

private struct Backdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct FilledButton: ButtonStyle {
    var color = Appearance.blue
    var secondary = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight: .medium))
            .frame(maxWidth: .infinity).padding(.vertical, 10)
            .foregroundStyle((secondary ? Color.primary : Color.white).opacity(enabled ? 1 : 0.5))
            .background((secondary ? Color.primary.opacity(0.08) : color).opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.45), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct InputStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.textFieldStyle(.plain).font(.system(size: 13))
            .padding(.horizontal, 9).padding(.vertical, 7)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Appearance.border))
    }
}

struct MainView: View {
    @ObservedObject var model: AppModel
    @State private var editing: VPNProfile?
    @State private var aboutVisible = false
    private var appVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? model.t("Unknown") }
    init(model: AppModel, editing: VPNProfile? = nil, aboutVisible: Bool = false) {
        self.model = model
        _editing = State(initialValue: editing)
        _aboutVisible = State(initialValue: aboutVisible)
    }
    var body: some View {
        ZStack {
            if model.settings.theme == .dark {
                Backdrop()
                Appearance.shade(0.48)
            } else {
                Color(nsColor: .windowBackgroundColor)
            }
            VStack(spacing: 0) {
                Text(AppIdentity.displayName).font(.system(size: 11, weight: .semibold))
                    .tracking(0.8).foregroundStyle(Color.primary.opacity(0.6))
                    .frame(maxWidth: .infinity).frame(height: 28)
                if model.licensesVisible {
                    OpenSourceView(model: model) { model.licensesVisible = false }
                } else if model.settingsVisible {
                    SettingsView(model: model)
                } else if aboutVisible {
                    about
                } else if let profile = editing {
                    ProfileEditor(model: model, profile: profile) { editing = nil }
                        .id(profile.id).padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else {
                    ConnectionCard(model: model).padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 12)
                    profileList.padding(.horizontal, 16)
                        .frame(maxHeight: .infinity, alignment: .top)
                    footer
                }
            }
            if model.tab == "logs" { logOverlay }
        }
        .frame(width: 400, height: 560)
        .ignoresSafeArea()
        .preferredColorScheme(model.colorScheme)
        .environment(\.colorScheme, model.colorScheme)
        .environment(\.locale, Locale(identifier: model.settings.language.rawValue))
        .foregroundStyle(Color.primary.opacity(0.88))
        .sheet(item: $model.certificate) { prompt in
            VStack(alignment: .leading, spacing: 16) {
                Label(model.t("Verify gateway certificate"), systemImage: "exclamationmark.shield").font(.headline)
                Text(model.t("Compare this SHA256 fingerprint with your administrator before trusting the gateway.")).font(.callout)
                Text(prompt.digest).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                HStack {
                    Button(model.t("Cancel")) { model.certificate = nil; model.disconnect() }
                    Spacer()
                    Button(model.t("Trust and Reconnect")) { model.trustCertificate(prompt) }
                }
            }.padding(20).frame(width: 340).preferredColorScheme(model.colorScheme)
        }
        // Presenting an alert on a hidden NSWindow makes AppKit order it front.
        // Keep tray errors pending until the user explicitly opens the window.
        .alert(AppIdentity.displayName, isPresented: Binding(get: { model.mainWindowVisible && model.error != nil && model.certificate == nil }, set: { if !$0 && model.mainWindowVisible { model.error = nil } })) {
            Button(model.t("OK")) { model.error = nil }
        } message: { Text(model.message(model.error ?? "")) }
    }
    private var profileList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.t("VPN PROFILES")).font(.system(size: 11, weight: .medium)).tracking(1.5)
                .foregroundStyle(Appearance.secondary).padding(.bottom, 2)
            if model.profiles.isEmpty {
                Text(model.t("No profiles yet. Create one to get started."))
                    .font(.system(size: 13)).foregroundStyle(Appearance.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 24)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(model.profiles) { profile in
                            HStack(spacing: 10) {
                                Button {
                                    model.selectedID = profile.id
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "server.rack").font(.system(size: 18))
                                            .foregroundStyle(Appearance.secondary).frame(width: 40, height: 40)
                                            .background(Appearance.shade(0.3), in: RoundedRectangle(cornerRadius: 8))
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(profile.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                            Text(profile.host).font(.system(size: 11)).foregroundStyle(Appearance.secondary).lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain).disabled(model.hasSession)
                                Button { editing = profile } label: { Image(systemName: "gearshape").font(.system(size: 13)) }
                                    .buttonStyle(.plain).foregroundStyle(Appearance.secondary).help(model.t(model.mayEdit ? "Edit profile" : "View profile"))
                                    .accessibilityLabel(model.f(model.mayEdit ? "Edit %@" : "View %@", profile.name))
                                Image(systemName: model.selectedID == profile.id ? "largecircle.fill.circle" : "circle")
                                        .font(.system(size: 19)).foregroundStyle(model.selectedID == profile.id ? Appearance.blue : Appearance.secondary)
                                    .accessibilityLabel(model.t(model.selectedID == profile.id ? "Selected" : "Not selected"))
                            }.padding(12)
                                .background(Appearance.shade(model.selectedID == profile.id ? 0.5 : 0.3), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(model.selectedID == profile.id ? Appearance.blue.opacity(0.3) : Appearance.border))
                        }
                    }
                }.frame(maxHeight: 224)
            }
            Button { editing = VPNProfile() } label: {
                Text(model.t("+ New Profile")).font(.system(size: 13)).foregroundStyle(Appearance.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(Appearance.shade(0.2), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            }.buttonStyle(.plain).disabled(!model.mayCreateProfile)
            Spacer(minLength: 0)
        }
    }
    private var footer: some View {
        HStack(spacing: 12) {
            Button { model.tab = "logs" } label: {
                Label(model.t("Logs"), systemImage: "doc.text")
                if !model.logs.isEmpty { Text("\(model.logs.count)").font(.system(size: 10)) }
            }.accessibilityLabel(model.t("Logs"))
            Spacer()
            Button { model.settingsVisible = true } label: { Image(systemName: "gearshape") }
                .help(model.t("Settings")).accessibilityLabel(model.t("Settings"))
            Button { aboutVisible = true } label: { Image(systemName: "info.circle") }
                .help(model.t("About")).accessibilityLabel(model.t("About"))
            Text("v\(appVersion)").font(.system(size: 11))
        }
        .font(.system(size: 12)).buttonStyle(.plain).foregroundStyle(Appearance.secondary)
        .padding(.horizontal, 16).frame(height: 34)
        .background(Appearance.shade(0.2)).overlay(alignment: .top) { Rectangle().fill(Appearance.border).frame(height: 1) }
    }
    private var logOverlay: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(model.t("Connection Logs")).font(.headline)
                Spacer()
                Button(model.t("Clear")) { model.logs = [] }.buttonStyle(.plain).foregroundStyle(Appearance.secondary)
                Button { model.tab = "connection" } label: { Image(systemName: "xmark") }.buttonStyle(.plain).accessibilityLabel(model.t("Close logs"))
            }
            ScrollView {
                Text(model.logs.isEmpty ? model.t("No logs yet.") : model.logs.joined(separator: "\n"))
                    .font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(16).padding(.top, 28).background(Appearance.logBackground)
    }
    private var about: some View {
        VStack(spacing: 16) {
            panelHeader("About", localizer: model.localizer) { aboutVisible = false }
            Spacer()
            Image(systemName: "lock.shield.fill").font(.system(size: 48)).foregroundStyle(Appearance.blue)
            Text(AppIdentity.displayName).font(.title3.bold())
            Text(model.f("Author: %@", AppIdentity.author)).font(.callout)
            Link(AppIdentity.authorURL.absoluteString, destination: AppIdentity.authorURL).font(.callout)
            Text(model.f("Version %@ · Native Swift", appVersion)).foregroundStyle(Appearance.secondary)
            Text(model.t("A native macOS VPN client powered by openfortivpn."))
                .font(.callout).multilineTextAlignment(.center).foregroundStyle(Appearance.secondary)
            Link(model.t("View source on GitHub"), destination: URL(string: "https://github.com/itstone/FortiVPNTray")!)
            Button(model.t("Open Source & Licenses")) { model.licensesVisible = true }
                .buttonStyle(.bordered)
            Spacer()
        }.padding(16)
    }
}

struct ConnectionCard: View {
    @ObservedObject var model: AppModel
    private var statusColor: Color {
        switch model.phase {
        case .connected: return .green
        case .connecting, .waiting: return model.settings.theme == .dark ? .yellow : .orange
        case .disconnecting: return .orange
        case .failed: return .red
        case .disconnected: return Color(red: 0.61, green: 0.64, blue: 0.69)
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(statusColor).frame(width: 12, height: 12)
                Text(model.t(model.phase == .waiting ? "Waiting for SAML login…" : model.phase.rawValue))
                    .font(.system(size: 14, weight: .medium))
                Spacer()
            }
            if model.phase == .connected {
                VStack(alignment: .leading, spacing: 4) {
                    Text((model.profiles.first { $0.id == model.activeID } ?? model.selected)?.name ?? "")
                    Text(model.f("IP: %@", model.ip))
                    if let since = model.since { Text(since, style: .timer).monospacedDigit() }
                    TrafficChart(samples: model.trafficHistory, localizer: model.localizer).padding(.top, 5)
                    HStack {
                        Text(model.f("● %@ down", StatisticsFormatter.speed(model.downloadRate))).foregroundStyle(Appearance.download)
                        Spacer()
                        Text(model.f("● %@ up", StatisticsFormatter.speed(model.uploadRate))).foregroundStyle(Appearance.upload)
                    }.font(.system(size: 11))
                    HStack {
                        Text(model.f("%@ received", StatisticsFormatter.bytes(model.received)))
                        Spacer()
                        Text(model.f("%@ sent", StatisticsFormatter.bytes(model.sent)))
                    }.font(.system(size: 10)).foregroundStyle(Appearance.secondary)
                }.font(.system(size: 12)).foregroundStyle(Appearance.secondary).padding(.leading, 20)
            }
            if let url = model.samlURL {
                Button(model.t("Open SAML sign-in in browser")) { NSWorkspace.shared.open(url) }
                    .buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(Appearance.blue)
            }
            Button(model.t(model.phase == .disconnecting ? "Disconnecting…" : (model.hasSession ? "Disconnect" : "Connect"))) {
                model.hasSession ? model.disconnect() : model.connect()
            }
            .buttonStyle(FilledButton(color: model.hasSession ? Appearance.disconnect : Appearance.blue))
            .disabled(model.phase == .disconnecting || model.helperBusy || (!model.hasSession && (model.selected == nil || !model.storageAvailable)))
        }
        .padding(16)
        .background(Appearance.shade(0.4), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(model.hasSession ? statusColor.opacity(0.2) : Appearance.border))
    }
}

struct TrayView: View {
    @ObservedObject var model: AppModel
    let openWindow: () -> Void
    let openSettings: () -> Void
    let quit: () -> Void
    var body: some View {
        VStack(spacing: 12) {
            ConnectionCard(model: model)
            if !model.hasSession && !model.profiles.isEmpty {
                Picker(model.t("Profile"), selection: $model.selectedID) {
                    ForEach(model.profiles) { profile in Text(profile.name).tag(Optional(profile.id)) }
                }.disabled(model.helperBusy)
            }
            if model.error != nil || model.certificate != nil {
                Button(model.t("Open window to review connection message…"), action: openWindow)
                    .font(.caption).foregroundStyle(.orange)
            }
            HStack {
                Button(model.t("Open Window"), action: openWindow)
                Spacer()
                Button(action: openSettings) { Image(systemName: "gearshape") }
                    .help(model.t("Settings")).accessibilityLabel(model.t("Settings"))
                Button(model.t("Quit"), action: quit)
            }.buttonStyle(.borderless).font(.system(size: 12))
        }.padding(16).frame(width: 400)
            .background(model.settings.theme == .dark ? Color(red: 0.035, green: 0.075, blue: 0.085) : Color(nsColor: .windowBackgroundColor))
            .foregroundStyle(Color.primary.opacity(0.88)).preferredColorScheme(model.colorScheme)
            .environment(\.colorScheme, model.colorScheme)
            .environment(\.locale, Locale(identifier: model.settings.language.rawValue))
    }
}

private func panelHeader(_ title: String, localizer: AppLocalizer, back: @escaping () -> Void) -> some View {
    HStack(spacing: 8) {
        Button(action: back) { Image(systemName: "chevron.left") }.buttonStyle(.plain).foregroundStyle(Appearance.secondary).accessibilityLabel(localizer.text("Back"))
        Text(localizer.text(title)).font(.system(size: 14, weight: .semibold))
        Spacer()
    }
}

struct ProfileEditor: View {
    @ObservedObject var model: AppModel
    @State var profile: VPNProfile
    var onDone: () -> Void
    @State private var password = ""
    @State private var portText = ""
    @State private var certificates = ""
    @State private var extraArguments = ""
    @State private var error: String?
    @State private var confirmDelete = false
    private var isNew: Bool { !model.profiles.contains { $0.id == profile.id } }
    private var isReadOnly: Bool { !isNew && !model.mayEdit }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                panelHeader(isNew ? "New Profile" : (isReadOnly ? "View Profile" : "Edit Profile"), localizer: model.localizer, back: onDone)
                if !isNew && !isReadOnly {
                    Button(model.t("Delete")) { confirmDelete = true }.buttonStyle(.plain).foregroundStyle(.red).font(.system(size: 12)).disabled(!model.mayEdit)
                }
            }
            if isReadOnly { Text(model.t(model.hasSession ? "Read-only. Disconnect to edit this profile." : "Read-only. Configuration storage is unavailable.")).font(.system(size: 12)).foregroundStyle(Appearance.secondary) }
            if let error { Text(model.message(error)).font(.system(size: 12)).foregroundStyle(.red) }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    field("Name") { TextField(model.t("My VPN"), text: $profile.name).modifier(InputStyle()).accessibilityLabel(model.t("Name")) }
                    HStack(alignment: .top, spacing: 10) {
                        field("Host") { TextField("vpn.example.com", text: $profile.host).modifier(InputStyle()).accessibilityLabel(model.t("Host")) }
                        field("Port") { TextField("8443", text: $portText).modifier(InputStyle()).accessibilityLabel(model.t("Port")) }.frame(width: 88)
                    }
                    field("Authentication") {
                        Picker(model.t("Authentication"), selection: $profile.authType) {
                            Text(model.t("Password")).tag(AuthType.password)
                            Text("SAML").tag(AuthType.saml)
                        }
                        .pickerStyle(.radioGroup).horizontalRadioGroupLayout().labelsHidden()
                        .accessibilityIdentifier("profile-authentication")
                    }
                    if profile.authType == .password {
                        field("Username") { TextField("john.doe", text: Binding(get: { profile.username ?? "" }, set: { profile.username = $0 })).modifier(InputStyle()).accessibilityLabel(model.t("Username")) }
                        field("Password") { SecureField(model.t(isReadOnly ? "Saved password is not displayed" : (isNew ? "Enter password" : "Leave empty to keep current")), text: $password).modifier(InputStyle()).accessibilityLabel(model.t("Password")) }
                    } else {
                        Text(model.t("Sign in through your browser when you connect.")).font(.system(size: 11)).foregroundStyle(Appearance.secondary)
                    }
                    field("Realm (optional)") { TextField(model.t("optional"), text: Binding(get: { profile.realm ?? "" }, set: { profile.realm = $0 })).modifier(InputStyle()).accessibilityLabel(model.t("Realm")) }
                    Toggle(model.t("Ignore certificate errors"), isOn: $profile.ignoreCertErrors).font(.system(size: 12)).toggleStyle(.checkbox).disabled(isReadOnly)
                    Text(model.t("Trusts whatever certificate the gateway presents. Only use on gateways you control.")).font(.system(size: 11)).foregroundStyle(Appearance.secondary)
                    DisclosureGroup(model.t("Trusted Certificates")) {
                        Text(model.t("SHA256 fingerprints · one per line")).font(.system(size: 11)).foregroundStyle(Appearance.secondary)
                        TextEditor(text: $certificates).font(.system(size: 11, design: .monospaced)).frame(height: 65)
                            .scrollContentBackground(.hidden).modifier(InputStyle()).accessibilityLabel(model.t("Trusted certificates")).disabled(isReadOnly)
                    }.font(.system(size: 12))
                    DisclosureGroup(model.t("Advanced arguments")) {
                        Text(model.t("One argument per line")).font(.system(size: 11)).foregroundStyle(Appearance.secondary)
                        TextEditor(text: $extraArguments).font(.system(size: 11, design: .monospaced)).frame(height: 55)
                            .scrollContentBackground(.hidden).modifier(InputStyle()).accessibilityLabel(model.t("Extra arguments")).disabled(isReadOnly)
                    }.font(.system(size: 12))
                }.padding(.trailing, 2)
            }
            HStack(spacing: 8) {
                if !isReadOnly {
                    Button(model.t("Save")) {
                        do {
                            guard let port = Int(portText), (1...65535).contains(port) else { throw VPNError("Enter a port between 1 and 65535.") }
                            profile.port = port
                            profile.trustedCerts = lines(certificates)
                            profile.extraArgs = lines(extraArguments)
                            try model.save(profile, password: password)
                            onDone()
                        } catch { self.error = error.localizedDescription }
                    }.buttonStyle(FilledButton()).keyboardShortcut(.defaultAction).disabled(!model.maySave(profile))
                }
                Button(model.t(isReadOnly ? "Done" : "Cancel"), action: onDone).buttonStyle(FilledButton(secondary: true)).keyboardShortcut(.cancelAction)
            }
        }
        .onAppear { portText = String(profile.port); certificates = profile.trustedCerts.joined(separator: "\n"); extraArguments = profile.extraArgs.joined(separator: "\n") }
        .confirmationDialog(model.f("Delete %@?", profile.name), isPresented: $confirmDelete) {
            Button(model.t("Delete Profile"), role: .destructive) { model.delete(profile); onDone() }
        } message: { Text(model.t("The saved password will also be removed from Keychain.")) }
    }
    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(model.t(title)).font(.system(size: 11)).foregroundStyle(Appearance.secondary)
            content().disabled(isReadOnly)
        }
    }
    private func lines(_ text: String) -> [String] { text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var confirmUninstall = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            panelHeader("Settings", localizer: model.localizer) { model.saveSettings(); model.settingsVisible = false }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    interface
                    vpnEngine
                    connectionHelper
                    connectionOptions
                }
                .buttonStyle(.bordered).controlSize(.regular)
                .font(.system(size: 12))
                // Overlay scrollers occupy the trailing edge of the viewport.
                // Keep all text and controls out of that area, even when shown.
                .padding(.trailing, 18).padding(.vertical, 2)
            }
            .scrollIndicators(.visible)
            .accessibilityIdentifier("settings-scroll")
            Divider()
            Button(model.t("Done")) { model.saveSettings(); model.settingsVisible = false }
                .buttonStyle(FilledButton(secondary: true)).keyboardShortcut(.defaultAction)
        }.padding(16)
        .confirmationDialog(model.t("Uninstall the connection helper?"), isPresented: $confirmUninstall) {
            Button(model.t("Uninstall Helper"), role: .destructive) { model.manageHelper(install: false) }
            Button(model.t("Cancel"), role: .cancel) { }
        } message: {
            Text(model.t("This removes the background connection helper. VPN connections will be unavailable until you reinstall it. Your profiles and saved passwords will be kept. macOS will request administrator permission."))
        }
        .onAppear { model.refreshDependencies(); if !model.smokeTest { model.refreshHelper() } }
    }
    private var interface: some View {
        section("Interface") {
            VStack(alignment: .leading, spacing: 6) {
                Text(model.t("Language")).foregroundStyle(Appearance.secondary)
                Picker(model.t("Language"), selection: $model.settings.language) {
                    Text("English").tag(AppLanguage.english)
                    Text("简体中文").tag(AppLanguage.simplifiedChinese)
                }.pickerStyle(.segmented).labelsHidden().frame(maxWidth: .infinity)
                    .accessibilityLabel(model.t("Language")).accessibilityIdentifier("settings-language")
                    .disabled(!model.storageAvailable)
                    .onChange(of: model.settings.language) { _ in model.saveSettings() }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(model.t("Appearance")).foregroundStyle(Appearance.secondary)
                Picker(model.t("Appearance"), selection: $model.settings.theme) {
                    Text(model.t("Dark")).tag(AppTheme.dark)
                    Text(model.t("Light")).tag(AppTheme.light)
                }.pickerStyle(.segmented).labelsHidden().frame(maxWidth: .infinity)
                    .accessibilityLabel(model.t("Appearance")).accessibilityIdentifier("settings-theme")
                    .disabled(!model.storageAvailable)
                    .onChange(of: model.settings.theme) { _ in model.saveSettings() }
            }
        }
    }
    private var vpnEngine: some View {
        section("VPN ENGINE") {
            Label(model.t(model.vpnDependency.engineInstalled ? "openfortivpn · Installed" : "openfortivpn · Not installed"),
                  systemImage: model.vpnDependency.engineInstalled ? "checkmark.circle.fill" : "exclamationmark.circle")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(model.vpnDependency.engineInstalled ? Appearance.download : Appearance.upload)
            caption("Required to connect. The connection helper is installed separately below.")
            Text(VPNDependencyStatus.enginePath).font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Appearance.secondary).textSelection(.enabled)
            HStack(spacing: 8) {
                Text(VPNDependencyStatus.installCommand).font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                Button(model.t("Copy")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(VPNDependencyStatus.installCommand, forType: .string)
                }.accessibilityLabel(model.t("Copy openfortivpn installation command"))
            }
            if !model.vpnDependency.engineInstalled {
                if model.vpnDependency.homebrewInstalled {
                    Button(model.t("Install in Terminal…")) { model.installVPNDependency() }
                        .buttonStyle(.borderedProminent).tint(Appearance.blue).disabled(model.hasSession)
                    caption("Runs brew install openfortivpn in Terminal. When it finishes, click Refresh to verify.")
                } else {
                    Link(model.t("Get Homebrew…"), destination: URL(string: "https://brew.sh")!)
                        .foregroundStyle(Appearance.blue)
                    caption("Install Homebrew first, then return here and click Refresh.")
                }
            }
            HStack(spacing: 8) {
                Link(model.t("Installation guide"), destination: URL(string: "https://formulae.brew.sh/formula/openfortivpn")!)
                    .foregroundStyle(Appearance.blue)
                Spacer(minLength: 4)
                Button(model.t("Refresh")) { model.refreshDependencies() }
            }
            if let feedback = model.dependencyFeedback {
                Text(model.message(feedback)).font(.system(size: 11)).foregroundStyle(Appearance.upload)
                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
        }.accessibilityIdentifier("vpn-engine-setup")
    }
    private var connectionHelper: some View {
        section("CONNECTION HELPER") {
            Label(model.t(model.helperStatus?.title ?? "Checking helper…"),
                  systemImage: model.helperStatus?.state == .ready ? "checkmark.circle.fill" : "exclamationmark.circle")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(model.helperStatus?.state == .ready ? Appearance.download : Appearance.upload)
            caption(model.helperStatus?.detail ?? "Reading installation and service status.")
            if model.hasSession {
                Label(model.t("VPN is active. Disconnect first to repair or uninstall the helper."), systemImage: "lock.fill")
                    .font(.system(size: 11)).foregroundStyle(Appearance.upload).fixedSize(horizontal: false, vertical: true)
            }
            if model.helperBusy {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text(model.t(model.helperOperation)) }
            }
            if let feedback = model.helperFeedback {
                Label(model.message(feedback), systemImage: model.helperFeedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 11)).foregroundStyle(model.helperFeedbackIsError ? Appearance.upload : Appearance.download)
                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
            HStack(spacing: 8) {
                Button(model.t(model.helperStatus?.state == .missing ? "Install Helper…" : "Repair / Reinstall Helper…")) { model.manageHelper(install: true) }
                    .buttonStyle(.borderedProminent).tint(Appearance.blue)
                    .disabled(model.hasSession || model.helperBusy || model.helperRefreshing)
                Spacer(minLength: 0)
                Button(model.t(model.helperRefreshing ? "Checking…" : "Refresh")) { model.refreshHelper() }
                    .disabled(model.helperBusy || model.helperRefreshing)
            }
            Button(model.t("Uninstall Helper…"), role: .destructive) { confirmUninstall = true }
                .tint(Appearance.disconnect)
                .disabled(model.hasSession || model.helperBusy || model.helperRefreshing || model.helperStatus == nil || model.helperStatus?.state == .missing)
            caption("Install and uninstall require macOS administrator permission. Uninstalling preserves your VPN profiles and passwords.")
        }.accessibilityIdentifier("settings-helper")
    }
    private var connectionOptions: some View {
        section("Connection") {
            Toggle(isOn: $model.settings.debugMode) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.t("Debug mode")).font(.system(size: 13))
                    caption("Show detailed connection logs.")
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.toggleStyle(.switch).disabled(!model.storageAvailable)
            Divider()
            Toggle(isOn: $model.settings.dnsFallback) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.t("DNS fallback")).font(.system(size: 13))
                    caption("Use system DNS only when the VPN supplies none. Changes apply to the next connection.")
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.toggleStyle(.switch).disabled(!model.storageAvailable)
        }
    }
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.t(title)).font(.system(size: 11, weight: .semibold)).tracking(0.6)
                .foregroundStyle(Appearance.secondary)
            content()
        }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Appearance.border))
    }
    private func caption(_ text: String) -> some View {
        Text(model.message(text)).font(.system(size: 11)).foregroundStyle(Appearance.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct OpenSourceView: View {
    @ObservedObject var model: AppModel
    var onDone: () -> Void
    @State private var documentTitle: String?
    @State private var documentText = ""
    @State private var resourceError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            panelHeader(documentTitle ?? "Open Source & Licenses", localizer: model.localizer) {
                if documentTitle != nil { documentTitle = nil } else { onDone() }
            }
            ScrollView {
                if documentTitle != nil {
                    Text(documentText).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("fortivpntray · MIT").font(.headline)
                        Text(model.f("Author: %@", AppIdentity.author))
                        Link(AppIdentity.authorURL.absoluteString, destination: AppIdentity.authorURL)
                        Link(model.t("Project source"), destination: URL(string: "https://github.com/itstone/FortiVPNTray")!)
                        Button(model.t("View project license")) { showDocument("LICENSE", title: "Project License") }
                        Divider()
                        Text("openfortivpn · GPL-3.0-or-later").font(.headline)
                        Text(model.t("VPN engine by Adrien Vergé and contributors. Installed separately through Homebrew; not included in this App. Its own license and OpenSSL terms apply."))
                        Link(model.t("Engine source and license"), destination: URL(string: "https://github.com/adrienverge/openfortivpn")!)
                        Divider()
                        Text(model.t("Rust Helper dependencies")).font(.headline)
                        Text(model.t("The bundled helper uses third-party libraries. View their locked versions, sources, copyrights and complete license texts offline."))
                        Button(model.t("View dependency notices and licenses")) {
                            showDocument("THIRD_PARTY_NOTICES.md", title: "Dependency Notices")
                        }
                        Button(model.t("Rust standard-library notices…")) {
                            guard let url = Bundle.main.url(forResource: "Rust-Standard-Library-Notices", withExtension: "html"), NSWorkspace.shared.open(url) else {
                                resourceError = "The bundled Rust notices could not be opened. Rebuild the App with macos/scripts/build.sh."
                                return
                            }
                        }
                        Text(model.t("Opens the complete notices from this build’s Rust toolchain in your browser. No network connection is required."))
                            .font(.system(size: 11)).foregroundStyle(Appearance.secondary)
                        if let resourceError { Text(model.message(resourceError)).foregroundStyle(.orange) }
                    }.font(.system(size: 12)).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 2)
                }
            }
        }.padding(16)
    }
    private func showDocument(_ name: String, title: String) {
        do {
            guard let url = Bundle.main.url(forResource: name, withExtension: nil) else {
                throw VPNError("License resource missing. Rebuild the App with macos/scripts/build.sh.")
            }
            documentText = try String(contentsOf: url, encoding: .utf8)
        } catch { documentText = model.message(error.localizedDescription) }
        documentTitle = title
    }
}

private struct TrafficChart: View {
    let samples: [AppModel.TrafficSample]
    let localizer: AppLocalizer
    private var maximum: Double { max(1024, samples.map { max($0.download, $0.upload) }.max() ?? 0) }
    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(StatisticsFormatter.speed(maximum)).font(.system(size: 10)).foregroundStyle(Appearance.secondary)
            Canvas { context, size in
                var grid = Path()
                grid.move(to: CGPoint(x: 0, y: size.height / 2))
                grid.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                context.stroke(grid, with: .color(.primary.opacity(0.08)), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                for upload in [false, true] {
                    let points = samples.enumerated().map { index, sample in
                        CGPoint(x: Double(60 - samples.count + index) / 59 * size.width,
                                y: size.height * (1 - (upload ? sample.upload : sample.download) / maximum))
                    }
                    guard let first = points.first, let last = points.last else { continue }
                    var line = Path()
                    line.move(to: first)
                    for point in points.dropFirst() { line.addLine(to: point) }
                    var area = line
                    area.addLine(to: CGPoint(x: last.x, y: size.height))
                    area.addLine(to: CGPoint(x: first.x, y: size.height))
                    area.closeSubpath()
                    let color: Color = upload ? Appearance.upload : Appearance.download
                    context.fill(area, with: .color(color.opacity(0.18)))
                    context.stroke(line, with: .color(color.opacity(0.7)), lineWidth: 1)
                }
            }.frame(height: 80).overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.primary.opacity(0.05)))
        }.accessibilityLabel(localizer.text("Download and upload history, last two minutes"))
    }
}
