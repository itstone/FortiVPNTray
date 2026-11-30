import Foundation

public struct VPNDependencyStatus: Equatable {
    public static let enginePath = "/opt/homebrew/bin/openfortivpn"
    public static let homebrewPath = "/opt/homebrew/bin/brew"
    public static let installCommand = "brew install openfortivpn"

    public let engineInstalled: Bool
    public let homebrewInstalled: Bool

    public init(engineInstalled: Bool, homebrewInstalled: Bool) {
        self.engineInstalled = engineInstalled
        self.homebrewInstalled = homebrewInstalled
    }

    public static func inspect(enginePath: String = VPNDependencyStatus.enginePath, homebrewPath: String = VPNDependencyStatus.homebrewPath) -> Self {
        let files = FileManager.default
        return Self(engineInstalled: files.isExecutableFile(atPath: enginePath),
                    homebrewInstalled: files.isExecutableFile(atPath: homebrewPath))
    }
}
