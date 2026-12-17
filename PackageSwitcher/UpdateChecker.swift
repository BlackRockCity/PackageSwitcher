import Foundation

enum UpdateChecker {
    static let installedVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.2"
    static let releasesURL = URL(string: "https://github.com/BlackRockCity/PackageSwitcher/releases")!
    private static let latestURL = URL(string: "https://api.github.com/repos/BlackRockCity/PackageSwitcher/releases/latest")!

    enum Result: Equatable {
        case current
        case available(version: String, releaseURL: URL, downloadURL: URL?)
    }

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let state: String
        }

        let tagName: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }

    static func check() async throws -> Result {
        var request = URLRequest(url: latestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("PackageSwitcher/\(installedVersion)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try result(for: data, installed: installedVersion)
    }

    static func result(for data: Data, installed: String) throws -> Result {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let release = try decoder.decode(Release.self, from: data)
        guard !release.draft, !release.prerelease else { throw URLError(.badServerResponse) }

        let tag = release.tagName
        let version = tag.first == "v" || tag.first == "V" ? String(tag.dropFirst()) : tag
        let local = try components(of: installed)
        let remote = try components(of: version)
        guard local.lexicographicallyPrecedes(remote) else { return .current }

        // Only link to a published app archive in this repository, never a source archive.
        let names = ["PackageSwitcher-\(version).zip", "PackageSwitcher-\(version)-macOS.zip", "PackageSwitcher.zip"]
        let archive = names.first { name in
            release.assets.contains { $0.name == name && $0.state == "uploaded" }
        }
        return .available(
            version: version,
            releaseURL: releasesURL.appendingPathComponent("tag").appendingPathComponent(tag),
            downloadURL: archive.map {
                releasesURL.appendingPathComponent("download").appendingPathComponent(tag).appendingPathComponent($0)
            }
        )
    }

    private static func components(of version: String) throws -> [UInt] {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { throw URLError(.cannotParseResponse) }
        var numbers = [UInt](repeating: 0, count: 3)
        for (index, part) in parts.enumerated() {
            guard part.allSatisfy({ $0.isASCII && $0.isNumber }), let number = UInt(part) else {
                throw URLError(.cannotParseResponse)
            }
            numbers[index] = number
        }
        return numbers
    }
}
