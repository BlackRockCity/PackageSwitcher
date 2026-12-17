//
//  PackageSwitcherTests.swift
//  PackageSwitcherTests
//
//  Created by BlackRockCity on 7/2/24.
//

import SwiftUI
import XCTest
@testable import PackageSwitcher

final class PackageSwitcherTests: XCTestCase {
    func testHomebrewOutputExactlyMatchesOriginalWorkingBlock() {
        XCTAssertEqual(PackageSwitcherService.profileBlock(for: .homebrew), Self.homebrewBlock)
    }

    func testMacPortsOutputExactlyMatchesOriginalWorkingBlock() {
        XCTAssertEqual(PackageSwitcherService.profileBlock(for: .macPorts), Self.macPortsBlock)
    }

    func testInfoPathKeepsOriginalSlashSyntax() {
        let result = PackageSwitcherService.previewContent(for: .macPorts, currentContent: Self.homebrewBlock)

        XCTAssertTrue(result.contains(#"export INFOPATH="/opt/local/share/info/$INFOPATH""#))
        XCTAssertFalse(result.contains(#"export INFOPATH="/opt/local/share/info:$INFOPATH""#))
    }

    func testManagedBlockMarkersAreNotInserted() {
        let result = PackageSwitcherService.previewContent(for: .macPorts, currentContent: "export EDITOR=vim\n")

        XCTAssertFalse(result.contains("# >>> PackageSwitcher >>>"))
        XCTAssertFalse(result.contains("# <<< PackageSwitcher <<<"))
    }

    func testDefaultProfileURLTargetsBashProfile() {
        XCTAssertEqual(PackageSwitcherService.defaultProfileURL.lastPathComponent, ".bash_profile")
    }

    func testDefaultProfileURLIsInsideCurrentUsersHomeDirectory() {
        XCTAssertEqual(
            PackageSwitcherService.defaultProfileURL.deletingLastPathComponent(),
            FileManager.default.homeDirectoryForCurrentUser
        )
    }

    func testCustomProfileURLCanBeInjected() {
        let profileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("PackageSwitcher-injected-profile")

        XCTAssertEqual(PackageSwitcherService(profileURL: profileURL).profileURL, profileURL)
    }

    func testDetectsHomebrewFromOriginalUncommentedEvalLine() {
        XCTAssertEqual(PackageSwitcherService.detectActiveManager(in: Self.homebrewBlock), .homebrew)
    }

    func testDetectsMacPortsFromOriginalMacPortsBlock() {
        XCTAssertEqual(PackageSwitcherService.detectActiveManager(in: Self.macPortsBlock), .macPorts)
    }

    func testDetectsUnknownWhenNeitherOriginalStateIsPresent() {
        XCTAssertEqual(PackageSwitcherService.detectActiveManager(in: "export EDITOR=vim\n"), .unknown)
    }

    func testDetectsMixedWhenBothManagersAreUncommented() {
        let content = """
        eval "$(/opt/homebrew/bin/brew shellenv)"
        export PATH="/opt/local/bin:/opt/local/sbin:$PATH"
        export MANPATH="/opt/local/share/man:$MANPATH"
        export INFOPATH="/opt/local/share/info/$INFOPATH"
        """

        XCTAssertEqual(PackageSwitcherService.detectActiveManager(in: content), .mixed)
    }

    func testSwitchingToHomebrewUsesOriginalReplacementBehavior() {
        let original = """
        export EDITOR=vim
        \(Self.macPortsBlock)
        alias ll="ls -la"
        """

        let result = PackageSwitcherService.previewContent(for: .homebrew, currentContent: original)

        XCTAssertTrue(result.contains(Self.homebrewBlock))
        XCTAssertFalse(result.contains(Self.macPortsBlock))
        XCTAssertTrue(result.contains("export EDITOR=vim"))
        XCTAssertTrue(result.contains("alias ll=\"ls -la\""))
    }

    func testSwitchingToMacPortsUsesOriginalReplacementBehavior() {
        let original = """
        export EDITOR=vim
        \(Self.homebrewBlock)
        alias ll="ls -la"
        """

        let result = PackageSwitcherService.previewContent(for: .macPorts, currentContent: original)

        XCTAssertTrue(result.contains(Self.macPortsBlock))
        XCTAssertFalse(result.contains(Self.homebrewBlock))
        XCTAssertTrue(result.contains("export EDITOR=vim"))
        XCTAssertTrue(result.contains("alias ll=\"ls -la\""))
    }

    func testPreviewMatchesContentThatWouldBeWritten() throws {
        let directory = try makeTemporaryDirectory()
        let profile = directory.appendingPathComponent(".bash_profile")
        try Self.homebrewBlock.write(to: profile, atomically: true, encoding: .utf8)
        let service = PackageSwitcherService(profileURL: profile)

        XCTAssertEqual(try service.previewSwitch(to: .macPorts), PackageSwitcherService.previewContent(for: .macPorts, currentContent: Self.homebrewBlock))
    }

    func testRepeatedSwitchesDoNotDuplicateOriginalBlocks() {
        let once = PackageSwitcherService.previewContent(for: .macPorts, currentContent: Self.homebrewBlock)
        let twice = PackageSwitcherService.previewContent(for: .macPorts, currentContent: once)

        XCTAssertEqual(twice.components(separatedBy: Self.macPortsBlock).count - 1, 1)
        XCTAssertEqual(twice.components(separatedBy: Self.homebrewBlock).count - 1, 0)
    }

    func testUnrelatedProfileContentIsPreserved() {
        let original = """
        export EDITOR=nano
        \(Self.homebrewBlock)
        alias gs="git status"
        """

        let result = PackageSwitcherService.previewContent(for: .macPorts, currentContent: original)

        XCTAssertTrue(result.contains("export EDITOR=nano"))
        XCTAssertTrue(result.contains("alias gs=\"git status\""))
    }

    func testCreatesBackupBeforeWriting() throws {
        let directory = try makeTemporaryDirectory()
        let profile = directory.appendingPathComponent(".bash_profile")
        try Self.homebrewBlock.write(to: profile, atomically: true, encoding: .utf8)
        let service = PackageSwitcherService(profileURL: profile)

        _ = try service.applySwitch(to: .macPorts)

        let backups = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix(".bash_profile.PackageSwitcherBackup-") }
        XCTAssertEqual(backups.count, 1)
        XCTAssertEqual(try String(contentsOf: directory.appendingPathComponent(backups[0])), Self.homebrewBlock)
    }

    func testProfilePreviewClassifiesActivePackageManagerLines() {
        let content = """
        eval "$(/opt/homebrew/bin/brew shellenv)"
        export PATH="/opt/local/bin:/opt/local/sbin:$PATH"
        export MANPATH="/opt/local/share/man:$MANPATH"
        export INFOPATH="/opt/local/share/info/$INFOPATH"
        """

        let lines = ProfilePreviewPresentation.lines(
            for: .current,
            content: content,
            currentContent: content
        )

        XCTAssertEqual(lines.map(\.role), [.active, .active, .active, .active])
    }

    func testProfilePreviewClassifiesCommentedPackageManagerLinesAsInactive() {
        let content = """
        #eval "$(/opt/homebrew/bin/brew shellenv)"
        #export PATH="/opt/local/bin:/opt/local/sbin:$PATH"
        #export MANPATH="/opt/local/share/man:$MANPATH"
        #export INFOPATH="/opt/local/share/info/$INFOPATH"
        """

        let lines = ProfilePreviewPresentation.lines(
            for: .current,
            content: content,
            currentContent: content
        )

        XCTAssertEqual(lines.map(\.role), [.inactive, .inactive, .inactive, .inactive])
    }

    func testProfilePreviewLeavesUnrelatedProfileLinesNeutral() {
        let lines = ProfilePreviewPresentation.lines(
            for: .current,
            content: "export EDITOR=vim\nalias ll=\"ls -la\"",
            currentContent: ""
        )

        XCTAssertEqual(lines.map(\.role), [.neutral, .neutral])
    }

    func testProfilePreviewMarksPreviewOnlyRowsAsChangedWithoutChangingText() {
        let preview = """
        eval "$(/opt/homebrew/bin/brew shellenv)"
        export EDITOR=vim
        """

        let lines = ProfilePreviewPresentation.lines(
            for: .preview,
            content: preview,
            currentContent: "export EDITOR=vim"
        )

        XCTAssertEqual(lines[0].text, #"eval "$(/opt/homebrew/bin/brew shellenv)""#)
        XCTAssertTrue(lines[0].differsFromCurrent)
        XCTAssertFalse(lines[1].differsFromCurrent)
    }

    func testProfilePreviewConsumesMatchingCurrentLineOccurrencesInPreviewOrder() {
        let lines = ProfilePreviewPresentation.lines(
            for: .preview,
            content: "alias ll=\"ls -la\"\nalias ll=\"ls -la\"",
            currentContent: "alias ll=\"ls -la\""
        )

        XCTAssertEqual(lines.map(\.text), ["alias ll=\"ls -la\"", "alias ll=\"ls -la\""])
        XCTAssertEqual(lines.map(\.differsFromCurrent), [false, true])
    }

    func testProfilePreviewClassifiesDiffHeadersBeforeChangeMarkers() {
        let content = """
        --- Current profile
        +++ Preview after applying
        - old line
        +new line
          context line
        """

        let lines = ProfilePreviewPresentation.lines(
            for: .diff,
            content: content,
            currentContent: ""
        )

        XCTAssertEqual(
            lines.map(\.role),
            [.diffHeader, .diffHeader, .removed, .added, .neutral]
        )
        XCTAssertEqual(lines[2].marker, "-")
        XCTAssertEqual(lines[2].displayText, "old line")
        XCTAssertEqual(lines[3].marker, "+")
        XCTAssertEqual(lines[3].displayText, "new line")
    }

    func testProfilePreviewPreservesBlankLines() {
        let lines = ProfilePreviewPresentation.lines(
            for: .current,
            content: "first\n\nthird\n",
            currentContent: ""
        )

        XCTAssertEqual(lines.map(\.text), ["first", "", "third", ""])
    }

    func testProfilePreviewClassifiesCRLFLinesAndPreservesBlankAndTrailingLines() {
        let content = "eval \"$(/opt/homebrew/bin/brew shellenv)\"\r\n\r\n"
            + "export INFOPATH=\"/opt/local/share/info/$INFOPATH\"\r\n"

        let lines = ProfilePreviewPresentation.lines(
            for: .current,
            content: content,
            currentContent: content
        )

        XCTAssertEqual(
            lines.map(\.text),
            [
                #"eval "$(/opt/homebrew/bin/brew shellenv)""#,
                "",
                #"export INFOPATH="/opt/local/share/info/$INFOPATH""#,
                ""
            ]
        )
        XCTAssertEqual(lines.map(\.role), [.active, .neutral, .active, .neutral])
    }

    @MainActor
    func testDiffPreservesRepeatedLinesAndFileOrder() {
        let diff = PackageSwitcherViewModel.diffText(
            from: "before\none\ntwo\nthree\nkeep\nkeep",
            to: "before\nfour\nfive\nkeep"
        )
        XCTAssertEqual(
            Array(diff.components(separatedBy: "\n").dropFirst(2)),
            ["- one", "- two", "- three", "- keep", "+ four", "+ five"]
        )
        let moved = PackageSwitcherViewModel.diffText(from: "one\ntwo\nthree", to: "two\nthree\none")
        XCTAssertEqual(Array(moved.components(separatedBy: "\n").suffix(2)), ["- one", "+ one"])
    }

    @MainActor
    func testSelectingAndCancellingDoesNotEditTheProfile() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(".bash_profile")
        let original = Self.homebrewBlock + "\n" + String(repeating: "export EDITOR=vim\n", count: 1_000)
        try original.write(to: url, atomically: true, encoding: .utf8)
        let model = PackageSwitcherViewModel(service: PackageSwitcherService(profileURL: url))
        model.previewMode = .diff
        let emptyDiff = model.selectedPreviewText
        model.selectTarget(.macPorts)
        XCTAssertTrue(model.canApply)
        XCTAssertEqual(model.activeManager, .homebrew)
        XCTAssertEqual(model.selectedPreviewText.components(separatedBy: "\n").count, 10)
        model.selectTarget(model.activeManager)
        XCTAssertFalse(model.canApply)
        XCTAssertEqual(model.selectedPreviewText, emptyDiff)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), original)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [".bash_profile"])
    }

    @MainActor
    func testFailedSwitchPreservesTargetAndCanBeRetriedAfterReload() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(".bash_profile")
        try Self.homebrewBlock.write(to: url, atomically: true, encoding: .utf8)
        let model = PackageSwitcherViewModel(service: PackageSwitcherService(profileURL: url))
        model.selectTarget(.macPorts)
        try FileManager.default.removeItem(at: url)
        model.applySelection()
        XCTAssertNotNil(model.errorMessage)
        XCTAssertNil(model.successMessage)
        XCTAssertEqual(model.selectedTarget, .macPorts)
        let updated = Self.homebrewBlock + "\nexport EDITOR=vim"
        try updated.write(to: url, atomically: true, encoding: .utf8)
        model.reloadFromDisk()
        XCTAssertNil(model.errorMessage)
        XCTAssertEqual(model.currentContents, updated)
        let reviewed = model.previewContents
        model.applySelection()
        XCTAssertNotNil(model.successMessage)
        XCTAssertEqual(model.activeManager, .macPorts)
        XCTAssertFalse(model.canApply)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), reviewed)
        XCTAssertTrue(model.currentContents.contains("export EDITOR=vim"))
    }

    @MainActor
    func testPreviewScrollsToLongLinesOutsideTheFirstScreen() async throws {
        let path = "export PATH=" + String(repeating: "$HOME/bin:", count: 40) + "$PATH"
        let comment = "# " + String(repeating: "配置", count: 80)
        let profile = comment + "\n" + String(repeating: "export EDITOR=vim\n", count: 100) + path
        let preview = ProfilePreview(mode: .current, content: profile, currentContent: profile)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 250),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: preview)
        window.contentView = host
        try await waitForWindowLayout()
        func scrollView(in view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
        }
        let scroll = try XCTUnwrap(scrollView(in: host))
        let document = try XCTUnwrap(scroll.documentView)
        XCTAssertGreaterThan(document.frame.width, 3_000)
        XCTAssertGreaterThan(document.frame.height, scroll.contentSize.height)
        document.scrollToVisible(NSRect(x: document.bounds.maxX - 1, y: document.bounds.maxY - 1, width: 1, height: 1))
        XCTAssertEqual(scroll.documentVisibleRect.maxX, document.bounds.maxX, accuracy: 1)
    }

    @MainActor
    func testPreviewDisclosureLocksWindowAndRestoresExpandedSize() async throws {
        try await checkPreviewResize(style: [.titled, .resizable, .closable])
    }

    @MainActor
    func testPreviewCollapseWithWindowGroupTitleBar() async throws {
        try await checkPreviewResize(style: [.titled, .resizable, .closable, .fullSizeContentView])
    }

    @MainActor
    private func checkPreviewResize(style: NSWindow.StyleMask) async throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(".bash_profile")
        try Self.homebrewBlock.write(to: url, atomically: true, encoding: .utf8)
        let model = PackageSwitcherViewModel(service: PackageSwitcherService(profileURL: url))
        let suite = "PackageSwitcherTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 800),
            styleMask: style, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let screen = try XCTUnwrap(window.screen ?? NSScreen.main)
        let available = screen.visibleFrame.size
        try XCTSkipIf(available.width < 815 || available.height < 730, "Display too small for both sizes")
        window.contentView = NSHostingView(rootView: ContentView(viewModel: model).defaultAppStorage(defaults))
        try await waitForExpandedWindow(window, height: available.height)
        XCTAssertEqual(window.frame.height, available.height, accuracy: 1)
        var frame = window.frame
        frame.size.width = 815
        window.setFrame(frame, display: true)

        let recorder = ResizeRecorder()
        window.delegate = recorder
        defaults.set(false, forKey: "isProfilePreviewExpanded")
        let deadline = ContinuousClock.now + .seconds(5)
        while window.styleMask.contains(.resizable), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        // Include any frame adjustment SwiftUI makes after the animation ends.
        try await waitForWindowLayout()
        window.delegate = nil
        let compact = window.frame.size
        var previousHeight = frame.height
        for sample in recorder.frames {
            XCTAssertLessThanOrEqual(sample.height, previousHeight, "Collapse must never grow the window")
            XCTAssertGreaterThanOrEqual(sample.height, compact.height, "Collapse must not overshoot")
            previousHeight = sample.height
        }
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            XCTAssertTrue(recorder.frames.contains { $0.height > compact.height && $0.height < frame.height })
            XCTAssertTrue(recorder.frames.allSatisfy { abs($0.maxY - frame.maxY) <= 1 })
        }
        XCTAssertEqual(compact.width, 760)
        XCTAssertLessThan(compact.height, 730)
        XCTAssertEqual(window.minSize, compact)
        XCTAssertEqual(window.maxSize, compact)
        XCTAssertFalse(window.styleMask.contains(.resizable))

        model.selectTarget(.macPorts)
        try await waitForWindowLayout()
        XCTAssertEqual(window.minSize, window.frame.size)
        XCTAssertEqual(window.maxSize, window.frame.size)
        XCTAssertFalse(window.styleMask.contains(.resizable))
        model.applySelection()
        try await waitForWindowLayout()
        XCTAssertNotNil(model.successMessage)
        XCTAssertGreaterThan(window.frame.height, compact.height)
        XCTAssertEqual(window.minSize, window.frame.size)
        XCTAssertEqual(window.maxSize, window.frame.size)
        XCTAssertFalse(window.styleMask.contains(.resizable))
        model.reloadFromDisk()
        try await waitForWindowLayout()
        XCTAssertEqual(window.frame.size, compact)

        defaults.set(true, forKey: "isProfilePreviewExpanded")
        try await waitForExpandedWindow(window, height: available.height)
        XCTAssertTrue(window.styleMask.contains(.resizable))
        XCTAssertEqual(window.frame.width, 815, accuracy: 1)
        XCTAssertEqual(window.frame.height, available.height, accuracy: 1)
        XCTAssertEqual(window.minSize.height, min(944, available.height), accuracy: 1)
        let host = try XCTUnwrap(window.contentView)
        XCTAssertLessThanOrEqual(host.fittingSize.height, window.contentRect(forFrameRect: frame).height + 1)
    }

    private final class ResizeRecorder: NSObject, NSWindowDelegate {
        var frames: [NSRect] = []

        func windowDidResize(_ notification: Notification) {
            if let window = notification.object as? NSWindow {
                frames.append(window.frame)
            }
        }
    }

    @MainActor
    private func waitForExpandedWindow(_ window: NSWindow, height: CGFloat) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while (abs(window.frame.height - height) > 1 || window.minSize.height < min(944, height)),
              ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private func waitForWindowLayout() async throws {
        // AppKit finishes the resize and SwiftUI reapplies its own size constraints.
        try await Task.sleep(for: .milliseconds(550))
    }

    func testUpdateCheckDoesNotOfferAnIncompleteZIP() throws {
        let uploading = Data("""
        {"tag_name":"v1.0.10","draft":false,"prerelease":false,
         "assets":[{"name":"PackageSwitcher-1.0.10.zip","state":"new"}]}
        """.utf8)
        XCTAssertEqual(try UpdateChecker.result(for: uploading, installed: "1.0.2"), .available(
            version: "1.0.10",
            releaseURL: UpdateChecker.releasesURL.appendingPathComponent("tag/v1.0.10"),
            downloadURL: nil
        ))
    }

    func testUpdateCheckSupportsAlternateAppZIPNames() throws {
        for archive in ["PackageSwitcher-1.0.3-macOS.zip", "PackageSwitcher.zip"] {
            let data = try releaseData("v1.0.3", archive: archive)
            XCTAssertEqual(try UpdateChecker.result(for: data, installed: "1.0.2"), .available(
                version: "1.0.3",
                releaseURL: UpdateChecker.releasesURL.appendingPathComponent("tag/v1.0.3"),
                downloadURL: UpdateChecker.releasesURL.appendingPathComponent("download/v1.0.3/\(archive)")
            ))
        }
    }

    func testNewerGitHubReleaseOffersThePublishedZIP() throws {
        let data = try releaseData("v1.0.10", archive: "PackageSwitcher-1.0.10.zip")
        let result = try UpdateChecker.result(for: data, installed: "1.0.2")
        XCTAssertEqual(result, .available(
            version: "1.0.10",
            releaseURL: try XCTUnwrap(URL(string: "https://github.com/BlackRockCity/PackageSwitcher/releases/tag/v1.0.10")),
            downloadURL: try XCTUnwrap(URL(string: "https://github.com/BlackRockCity/PackageSwitcher/releases/download/v1.0.10/PackageSwitcher-1.0.10.zip"))
        ))
    }

    func testUpdateCheckDoesNotOfferAnEqualOrOlderRelease() throws {
        for tag in ["1.0.2", "v1.0.2", "v1.0.1", "v1.0", "0.10.20"] {
            XCTAssertEqual(try UpdateChecker.result(for: releaseData(tag), installed: "1.0.2"), .current)
        }
        XCTAssertEqual(try UpdateChecker.result(for: releaseData("1.2"), installed: "1.2.0"), .current)
    }

    func testNewReleaseWithoutAppArchiveLinksToGitHubOnly() throws {
        let expected = UpdateChecker.Result.available(
            version: "2.0",
            releaseURL: UpdateChecker.releasesURL.appendingPathComponent("tag/2.0"),
            downloadURL: nil
        )
        for archive in [nil, "Source.zip", "PackageSwitcher-1.0.1.zip", "PackageSwitcher-2.0.dmg"] {
            let data = try releaseData("2.0", archive: archive)
            XCTAssertEqual(try UpdateChecker.result(for: data, installed: "1.0.2"), expected)
        }
    }

    func testUpdateCheckRejectsUnpublishedAndInvalidReleases() throws {
        let invalid = try [
            releaseData("v2.0.0", draft: true), releaseData("v2.0.0", prerelease: true),
            releaseData("v2.0.0-beta"), releaseData("v2..1"), releaseData("v2.0/other"),
            Data("{}".utf8)
        ]
        for data in invalid {
            XCTAssertThrowsError(try UpdateChecker.result(for: data, installed: "1.0.2"))
        }
    }

    private func releaseData(
        _ tag: String, archive: String? = nil, draft: Bool = false, prerelease: Bool = false
    ) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "tag_name": tag,
            "draft": draft,
            "prerelease": prerelease,
            "assets": archive.map { [["name": $0, "state": "uploaded"]] } ?? []
        ] as [String: Any])
    }

    func testStringCatalogContainsEveryRequiredLocaleForEveryKey() throws {
        let catalogURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("PackageSwitcher/Localizable.xcstrings")
        let data = try Data(contentsOf: catalogURL)
        let catalog = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        let strings = try XCTUnwrap(catalog["strings"] as? [String: Any])
        let requiredLocales = Set([
            "en", "zh-Hans", "es", "fr", "de", "ja", "ko", "pt", "ar", "hi"
        ])

        XCTAssertEqual(catalog["sourceLanguage"] as? String, "en")
        XCTAssertFalse(strings.isEmpty)

        for (key, value) in strings {
            let entry = try XCTUnwrap(value as? [String: Any], "Invalid entry: \(key)")
            let localizations = try XCTUnwrap(
                entry["localizations"] as? [String: Any],
                "Missing localizations: \(key)"
            )
            XCTAssertEqual(
                Set(localizations.keys),
                requiredLocales,
                "Incomplete locales for \(key)"
            )
        }
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PackageSwitcherTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static let homebrewBlock = """
    eval "$(/opt/homebrew/bin/brew shellenv)"
    #export PATH="/opt/local/bin:/opt/local/sbin:$PATH"
    #export MANPATH="/opt/local/share/man:$MANPATH"
    #export INFOPATH="/opt/local/share/info/$INFOPATH"
    """

    private static let macPortsBlock = """
    #eval "$(/opt/homebrew/bin/brew shellenv)"
    export PATH="/opt/local/bin:/opt/local/sbin:$PATH"
    export MANPATH="/opt/local/share/man:$MANPATH"
    export INFOPATH="/opt/local/share/info/$INFOPATH"
    """
}
