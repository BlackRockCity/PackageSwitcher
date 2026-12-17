//
//  ContentView.swift
//  PackageSwitcher
//
//  Created by BlackRockCity on 7/2/24.
//

import SwiftUI
import AppKit

struct ContentView: View {
    private enum Layout {
        static let minWidth: CGFloat = 760
        static let defaultExpandedWindowSize = NSSize(width: 900, height: 900)
        static let idealWidth = defaultExpandedWindowSize.width
        static let expandedMinHeight: CGFloat = 944

        // WindowGroup extends the content view under the title bar. SwiftUI's
        // measured layout excludes that area, even with .fullSizeContentView.
        static func chromeHeight(of window: NSWindow) -> CGFloat {
            window.frame.height - window.contentLayoutRect.height
        }

        static func minimumExpandedSize(for window: NSWindow) -> NSSize {
            let availableHeight = window.screen?.visibleFrame.height ?? expandedMinHeight
            return NSSize(width: minWidth, height: min(availableHeight, expandedMinHeight))
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var viewModel: PackageSwitcherViewModel
    @AppStorage("isProfilePreviewExpanded") private var isProfilePreviewExpanded = true
    @AppStorage("expandedWindowWidth") private var expandedWindowWidth = Double(Layout.defaultExpandedWindowSize.width)
    @AppStorage("expandedWindowHeight") private var expandedWindowHeight = Double(Layout.defaultExpandedWindowSize.height)
    @State private var hostingWindow: NSWindow?
    @State private var collapsedContentHeight: CGFloat = 0
    @State private var settledExpansion: Bool?
    @State private var collapseStartFrame: NSRect?

    @MainActor
    init(viewModel: PackageSwitcherViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? PackageSwitcherViewModel())
    }

    var body: some View {
        let minimumHeight = minimumContentHeight
        let locked = !isProfilePreviewExpanded && settledExpansion == false
        let collapseLimit = isProfilePreviewExpanded ? nil : collapseStartFrame.map { $0.height - chromeHeight }
        VStack(alignment: .leading, spacing: 0) {
            header
            profileSummary
                .padding(.top, 18)
            switchSection
                .padding(.top, 18)
            actionSection
                .padding(.vertical, 14)
            messagesSection
            Divider()
            previewSection
                .padding(.top, 14)
                .frame(maxHeight: isProfilePreviewExpanded ? .infinity : nil, alignment: .top)
            supportFooter
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, isProfilePreviewExpanded ? 20 : 50)
        .frame(width: isProfilePreviewExpanded ? nil : Layout.minWidth)
        .fixedSize(horizontal: false, vertical: !isProfilePreviewExpanded)
        .onGeometryChange(for: CGFloat.self) { geometry in
            isProfilePreviewExpanded ? 0 : ceil(geometry.size.height)
        } action: { height in
            collapsedContentHeight = height
        }
        .frame(
            maxWidth: locked ? nil : .infinity,
            minHeight: locked ? nil : 0,
            maxHeight: locked ? nil : (collapseLimit ?? .infinity),
            alignment: .topLeading
        )
        .background(Color(nsColor: .windowBackgroundColor))
        .background(
            WindowReader(window: $hostingWindow) { window in
                configureWindow(window, height: collapsedContentHeight, animate: false)
            }
        )
        .frame(
            minWidth: Layout.minWidth,
            idealWidth: Layout.idealWidth,
            minHeight: minimumHeight,
            idealHeight: isProfilePreviewExpanded ? preferredContentHeight : nil
        )
        .onChange(of: collapsedContentHeight) { _, height in
            guard let hostingWindow else { return }
            if height > 0 && settledExpansion == true && collapseStartFrame == nil {
                collapseStartFrame = hostingWindow.frame
            }
            configureWindow(hostingWindow, height: height, animate: settledExpansion != nil && !reduceMotion)
        }
        .onChange(of: viewModel.errorMessage ?? viewModel.successMessage) { _, message in
            if let message {
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "app.title"))
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("appTitle")
                Text(String(localized: "app.subtitle"))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("appSubtitle")
            }
        }
    }

    private var profileSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "status.current_manager"))
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("currentManagerHeading")
                    Text(viewModel.activeManager.displayName)
                        .font(.title.weight(.semibold))
                        .accessibilityIdentifier("activeManagerValue")
                }
                if viewModel.hasPendingChanges {
                    Image(systemName: "arrow.forward")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(viewModel.activeManager.isSwitchable
                            ? String(localized: "status.proposed")
                            : String(localized: "badge.selected"))
                            .font(.callout.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(viewModel.selectedTarget.displayName)
                            .font(.title.weight(.semibold))
                            .accessibilityIdentifier("proposedManagerValue")
                    }
                }
                Spacer(minLength: 0)
                Button(action: viewModel.reloadFromDisk) {
                    Label(String(localized: "action.reload"), systemImage: "arrow.clockwise")
                }
                .help(String(localized: "action.reload.help"))
                .keyboardShortcut("r", modifiers: .command)
                .accessibilityIdentifier("reloadButton")
            }
            Divider()
            HStack(spacing: 10) {
                Image(systemName: "doc.text")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(String(localized: "profile.file"))
                    .fontWeight(.medium)
                    .accessibilityIdentifier("profileFileLabel")
                Text(verbatim: viewModel.profilePath)
                    .font(.callout.monospaced())
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .environment(\.layoutDirection, .leftToRight)
                    .help(viewModel.profilePath)
                    .accessibilityIdentifier("profilePathValue")
            }
        }
        .padding(18)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
    }

    private var switchSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "switch.section"))
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 14) {
                packageManagerCards
            }
            Text(String(localized: "app.profile_helper"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var packageManagerCards: some View {
        PackageManagerCard(
            choice: .homebrew,
            description: String(localized: "card.homebrew.description"),
            symbolName: "mug.fill",
            isActive: viewModel.activeManager == .homebrew,
            isSelected: viewModel.selectedTarget == .homebrew,
            isInstalled: viewModel.isHomebrewInstalled,
            action: { viewModel.selectTarget(.homebrew) }
        )
        .accessibilityIdentifier("homebrewCard")

        PackageManagerCard(
            choice: .macPorts,
            description: String(localized: "card.macports.description"),
            symbolName: "shippingbox.fill",
            isActive: viewModel.activeManager == .macPorts,
            isSelected: viewModel.selectedTarget == .macPorts,
            isInstalled: viewModel.areMacPortsPathsPresent,
            action: { viewModel.selectTarget(.macPorts) }
        )
        .accessibilityIdentifier("macPortsCard")
    }

    private var actionSection: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                selectionSummary
                Spacer(minLength: 8)
                actionButtons
            }
            VStack(alignment: .leading, spacing: 8) {
                selectionSummary
                HStack(spacing: 12) { actionButtons }
            }
        }
    }

    @ViewBuilder
    private var selectionSummary: some View {
        if viewModel.successMessage == nil {
            Label {
                Text(viewModel.hasPendingChanges
                    ? String(localized: "notice.backup")
                    : String(localized: "notice.selection"))
            } icon: {
                Image(systemName: viewModel.hasPendingChanges ? "clock.arrow.circlepath" : "hand.point.up.left")
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("selectionSummary")
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        if viewModel.hasPendingChanges, viewModel.activeManager.isSwitchable {
            Button(String(localized: "action.cancel_selection")) {
                viewModel.selectTarget(viewModel.activeManager)
            }
            .help(String(localized: "action.cancel_selection.help"))
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("cancelSelection")
        }
        Button(viewModel.primaryButtonTitle, action: viewModel.applySelection)
            .buttonStyle(.borderedProminent)
            .tint(viewModel.canApply ? Color.accentColor : Color.secondary)
            .controlSize(.large)
            .disabled(!viewModel.canApply)
            .help(viewModel.canApply
                ? String(localized: "action.apply.help")
                : String(localized: "action.no_changes.help"))
            .accessibilityIdentifier("applyButton")
    }

    @ViewBuilder
    private var messagesSection: some View {
        if let error = viewModel.errorMessage {
            AlertCard(message: error, systemImage: "exclamationmark.circle.fill", tint: .red)
                .accessibilityIdentifier("errorBanner")
        } else if let success = viewModel.successMessage {
            AlertCard(message: success, systemImage: "checkmark.circle.fill", tint: .green)
                .accessibilityIdentifier("successBanner")
        }
        if !viewModel.warnings.isEmpty {
            AlertCard(
                message: viewModel.warnings.joined(separator: "\n"),
                systemImage: "exclamationmark.triangle.fill",
                tint: .orange
            )
            .accessibilityIdentifier("profileWarnings")
        }
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    previewHeading
                    Spacer()
                    if isProfilePreviewExpanded { previewPicker }
                }
                VStack(alignment: .leading, spacing: 8) {
                    previewHeading
                    if isProfilePreviewExpanded { previewPicker }
                }
            }
            if isProfilePreviewExpanded {
                ProfilePreview(
                    mode: profilePreviewMode,
                    content: viewModel.selectedPreviewText,
                    currentContent: viewModel.currentContents
                )
            }
        }
    }

    private var previewHeading: some View {
        Button {
            // Capture the frame before SwiftUI swaps the layout and footer padding.
            if isProfilePreviewExpanded, let hostingWindow {
                collapseStartFrame = hostingWindow.frame
            }
            isProfilePreviewExpanded.toggle()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isProfilePreviewExpanded ? "chevron.down" : "chevron.forward")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 12)
                Text(String(localized: "preview.section"))
                    .font(.title3.weight(.semibold))
                    .accessibilityIdentifier("previewHeading")
            }
            .frame(minHeight: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isProfilePreviewExpanded
            ? String(localized: "preview.collapse.help")
            : String(localized: "preview.expand.help"))
        .accessibilityLabel(String(localized: "preview.section"))
        .accessibilityValue(isProfilePreviewExpanded
            ? String(localized: "access.expanded")
            : String(localized: "access.collapsed"))
        .accessibilityIdentifier("profilePreviewDisclosure")
    }

    private var supportFooter: some View {
        HStack {
            Spacer()
            Link(destination: AppLinks.support) {
                Text(String(localized: "support.development"))
            }
            .font(.callout)
            .help(String(localized: "support.open_link"))
            .accessibilityLabel(String(localized: "support.open_link"))
            .accessibilityIdentifier("supportLink")
        }
    }

    private var previewPicker: some View {
        Picker(String(localized: "access.preview_picker"), selection: $viewModel.previewMode) {
            ForEach(PackageSwitcherViewModel.PreviewMode.allCases) { mode in
                Text(mode.displayName).tag(mode)
            }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .fixedSize(horizontal: true, vertical: false)
        .help(String(localized: "preview.picker.help"))
        .accessibilityLabel(String(localized: "access.preview_picker"))
        .accessibilityIdentifier("previewModePicker")
    }

    private var profilePreviewMode: ProfilePreviewMode {
        switch viewModel.previewMode {
        case .current:
            return .current
        case .preview:
            return .preview
        case .diff:
            return .diff
        }
    }

    private var chromeHeight: CGFloat {
        hostingWindow.map(Layout.chromeHeight(of:)) ?? 0
    }

    private var minimumContentHeight: CGFloat? {
        guard isProfilePreviewExpanded, settledExpansion == true, let hostingWindow else { return nil }
        return Layout.minimumExpandedSize(for: hostingWindow).height - chromeHeight
    }

    private var preferredContentHeight: CGFloat {
        max(minimumContentHeight ?? 0, preferredExpandedWindowSize.height - chromeHeight)
    }

    private func configureWindow(_ window: NSWindow, height: CGFloat, animate: Bool) {
        DispatchQueue.main.async {
            let expanded = height == 0
            guard expanded == isProfilePreviewExpanded, height == collapsedContentHeight else { return }

            // Both SwiftUI and AppKit must allow intermediate sizes until the resize finishes.
            let target: NSRect
            if expanded {
                window.styleMask.insert(.resizable)
                window.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
                target = expandedFrame(for: window)
            } else {
                let frameHeight = height + Layout.chromeHeight(of: window)
                let start = collapseStartFrame ?? window.frame
                target = NSRect(x: start.minX, y: start.maxY - frameHeight,
                                width: Layout.minWidth, height: frameHeight)
            }

            func finishResize() {
                guard expanded == isProfilePreviewExpanded, height == collapsedContentHeight else { return }
                if expanded {
                    window.minSize = Layout.minimumExpandedSize(for: window)
                } else {
                    window.styleMask.remove(.resizable)
                    window.minSize = target.size
                    window.maxSize = target.size
                    if let start = collapseStartFrame {
                        expandedWindowWidth = Double(start.width)
                        expandedWindowHeight = Double(start.height)
                    }
                }
                settledExpansion = expanded
                collapseStartFrame = nil
            }

            if animate && window.frame != target {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = window.animationResizeTime(target)
                    context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    window.animator().setFrame(target, display: true)
                } completionHandler: {
                    finishResize()
                }
            } else {
                if window.frame != target {
                    window.setFrame(target, display: true)
                }
                finishResize()
            }
        }
    }

    private var preferredExpandedWindowSize: NSSize {
        NSSize(
            width: max(CGFloat(expandedWindowWidth), Layout.minWidth),
            height: max(CGFloat(expandedWindowHeight), Layout.defaultExpandedWindowSize.height)
        )
    }

    private func expandedFrame(for window: NSWindow) -> NSRect {
        let screenFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        let targetSize = preferredExpandedWindowSize

        guard let screenFrame else {
            let targetWidth = max(window.frame.width, targetSize.width)
            return NSRect(
                x: window.frame.origin.x,
                y: window.frame.origin.y,
                width: targetWidth,
                height: targetSize.height
            )
        }

        let targetWidth = min(max(window.frame.width, targetSize.width), screenFrame.width)
        return NSRect(
            x: min(max(window.frame.origin.x, screenFrame.minX), screenFrame.maxX - targetWidth),
            y: screenFrame.minY,
            width: targetWidth,
            height: screenFrame.height
        )
    }
}

private struct WindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?
    let onWindowChange: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            updateWindow(from: view)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            updateWindow(from: nsView)
        }
    }

    private func updateWindow(from view: NSView) {
        guard let resolvedWindow = view.window else { return }
        if window !== resolvedWindow {
            window = resolvedWindow
            onWindowChange(resolvedWindow)
        }
    }
}

private struct PackageManagerCard: View {
    let choice: PackageManagerChoice
    let description: String
    let symbolName: String
    let isActive: Bool
    let isSelected: Bool
    let isInstalled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: symbolName)
                        .font(.title2.weight(.medium))
                        .foregroundStyle(tint)
                        .frame(width: 42, height: 42)
                        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityHidden(true)
                    Text(choice.displayName)
                        .font(.title2.weight(.semibold))
                    Spacer(minLength: 0)
                    if isActive {
                        Label(String(localized: "badge.active"), systemImage: "checkmark.seal.fill")
                            .font(.caption.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .foregroundStyle(.green)
                            .background(Color.green.opacity(0.12), in: Capsule())
                    }
                }
                Text(description)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !isInstalled {
                    Label(String(localized: "badge.not_installed"), systemImage: "exclamationmark.triangle")
                        .font(.callout.weight(.medium))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected ? Color.accentColor.opacity(0.065) : Color.primary.opacity(0.025),
                in: RoundedRectangle(cornerRadius: 12)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        isSelected ? Color.accentColor : Color.primary.opacity(0.22),
                        lineWidth: isSelected ? 2 : 1
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isActive
            ? String(localized: "card.active.help")
            : String(localized: "card.select.help"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var tint: Color {
        choice == .homebrew ? .orange : .blue
    }
}

private struct AlertCard: View {
    let message: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
            Text(verbatim: message)
                .font(.callout.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
        .padding(.bottom, 12)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
