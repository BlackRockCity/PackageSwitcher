//
//  PackageSwitcherApp.swift
//  PackageSwitcher
//
//  Created by BlackRockCity on 7/2/24.
//

import SwiftUI
import AppKit

enum AppLinks {
    static let support = URL(string: "https://buymeacoffee.com/blackrockcity")!
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct PackageSwitcherApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var updateRequest = 0

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .defaultSize(width: 900, height: 900)
        .commands {
            AppCommands(updateRequest: $updateRequest)
        }

        Window(String(localized: "about.title"), id: "about") {
            AboutView()
        }
        .defaultSize(width: 420, height: 360)
        .windowResizability(.contentSize)

        Window(String(localized: "updates.title"), id: "updates") {
            UpdateView(request: $updateRequest)
        }
        .windowResizability(.contentSize)
    }
}

private struct AppCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    @Binding var updateRequest: Int

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button(String(localized: "about.menu")) {
                openWindow(id: "about")
            }
            Button(String(localized: "updates.menu")) {
                updateRequest += 1
                openWindow(id: "updates")
            }
            .accessibilityIdentifier("checkForUpdates")
        }
    }
}

private struct UpdateView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var request: Int
    @State private var result: Result<UpdateChecker.Result, Error>?

    private var dismissTitle: String {
        if case .success(.available) = result { return String(localized: "updates.later") }
        return String(localized: "updates.close")
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            Text(String(format: String(localized: "updates.installed"), UpdateChecker.installedVersion))
                .foregroundStyle(.secondary)
            switch result {
            case nil:
                ProgressView(String(localized: "updates.checking"))
                    .progressViewStyle(.linear)
            case .success(.current):
                Text(String(localized: "updates.current"))
                    .font(.headline)
            case let .success(.available(version, releaseURL, downloadURL)):
                Text(String(format: String(localized: "updates.available"), version))
                    .font(.headline)
                if let downloadURL {
                    Link(String(localized: "updates.download"), destination: downloadURL)
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("downloadUpdateZIP")
                }
                Link(String(localized: "updates.release_notes"), destination: releaseURL)
                    .accessibilityIdentifier("viewReleaseNotes")
            case .failure:
                Text(String(localized: "updates.failed"))
                Button(String(localized: "updates.retry")) {
                    request += 1
                }
                Link(String(localized: "updates.github"), destination: UpdateChecker.releasesURL)
            }
            Button(dismissTitle) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("dismissUpdate")
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(width: 400)
        .fixedSize(horizontal: false, vertical: true)
        .task(id: request) {
            // Restoring a window on launch must not initiate a network request.
            guard request > 0 else {
                dismiss()
                return
            }
            result = nil
            do {
                let response = try await UpdateChecker.check()
                guard !Task.isCancelled else { return }
                result = .success(response)
            } catch {
                if !Task.isCancelled { result = .failure(error) }
            }
        }
    }
}

private struct AboutView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)

            VStack(spacing: 5) {
                Text(String(localized: "app.title"))
                    .font(.title.weight(.semibold))
                Text(
                    String(
                        format: String(localized: "about.version"),
                        UpdateChecker.installedVersion
                    )
                )
                .foregroundStyle(.secondary)
            }

            Text(String(localized: "about.description"))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Link(AppLinks.support.absoluteString, destination: AppLinks.support)
                .help(String(localized: "support.open_link"))
                .accessibilityLabel(String(localized: "support.open_link"))

            Text(String(localized: "about.license"))
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(28)
        .frame(width: 420)
    }
}
