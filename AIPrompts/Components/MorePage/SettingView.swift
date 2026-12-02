//
//  SettingView.swift
//  AIPrompts
//
//  Created by Lulin Yang on 2025/7/18.
//
import Dependencies
import SharingGRDB
import SwiftUI
import UniformTypeIdentifiers

struct SettingView: View {
    @AppStorage("vibrateEnabled") private var vibrateEnabled: Bool = true
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage("showContextEngineeringTips") private var showContextEngineeringTips: Bool = true

    @Dependency(\.defaultDatabase) private var database
    @ObservedObject private var consent = ConsentManager.shared
    @Environment(\.openURL) private var openURL

    @State private var backupDocument: LibraryBackupDocument?
    @State private var isExportingBackup = false
    @State private var isImportingBackup = false
    @State private var pendingRestore: LibraryBackup?
    @State private var backupMessage: BackupMessage?

    private struct BackupMessage: Identifiable {
        let id = UUID()
        let title: String
        let message: String
    }

    /// Backups are a few hundred KB; anything far bigger isn't one.
    private static let maxBackupFileSize = 50 * 1024 * 1024

    var body: some View {
        List {
            preferences
            promptCreation
            Section("Quick Launch") {
                NavigationLink {
                    QuickLaunchSettingsView()
                } label: {
                    settingsLabel("Choose Assistants", icon: "bolt")
                }
            }
            .listRowBackground(AIStudioPalette.surface)
            backup
            privacy
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(16)
        .scrollContentBackground(.hidden)
        .background(AIStudioPalette.canvas.ignoresSafeArea())
        .readableContentWidth(maxWidth: 620)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(
            isPresented: $isExportingBackup,
            document: backupDocument,
            contentType: .json,
            defaultFilename: LibraryBackup.defaultFilename
        ) { result in
            backupDocument = nil
            if case let .failure(error) = result {
                backupMessage = BackupMessage(title: String(localized: "Export Failed"), message: error.localizedDescription)
            }
        }
        .fileImporter(isPresented: $isImportingBackup, allowedContentTypes: [.json]) { result in
            switch result {
            case let .success(url):
                readBackup(at: url)
            case let .failure(error):
                backupMessage = BackupMessage(title: String(localized: "Restore Failed"), message: error.localizedDescription)
            }
        }
        .alert(
            "Restore Backup?",
            isPresented: Binding(
                get: { pendingRestore != nil },
                set: { if !$0 { pendingRestore = nil } }
            ),
            presenting: pendingRestore
        ) { backup in
            Button("Restore") {
                restore(backup)
            }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            Text("This backup has \(backup.promptCount) prompts, \(backup.vibePromptCount) vibe prompts and \(backup.chatCount) chats. Prompts with the same title are updated to the backup's version and the rest are added. Nothing is deleted.")
        }
        .alert(item: $backupMessage) { message in
            Alert(title: Text(message.title), message: Text(message.message), dismissButton: .default(Text("OK")))
        }
    }

    private var preferences: some View {
        Section {
            Picker(selection: $appearance) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.displayName).tag(option)
                }
            } label: {
                settingsLabel("Appearance", icon: "circle.lefthalf.filled")
            }
            .pickerStyle(.menu)
            .onChange(of: appearance) { _, _ in
                Haptics.shared.vibrateIfEnabled()
            }

            Toggle(isOn: $vibrateEnabled) {
                settingsLabel("Vibrate", icon: "iphone.radiowaves.left.and.right")
            }
        }
        .listRowBackground(AIStudioPalette.surface)
    }

    private var promptCreation: some View {
        Section {
            Toggle(isOn: $showContextEngineeringTips) {
                settingsLabel("Show Context Engineering Tips", icon: "lightbulb")
            }

            Button(action: forgetFilledInBlanks) {
                settingsLabel("Forget Filled-In Blanks", icon: "eraser")
            }
        } header: {
            Text("Prompt Creation")
        } footer: {
            Text("Values you type into blanks like {{topic}} are remembered on this device to fill the same blank next time.")
        }
        .listRowBackground(AIStudioPalette.surface)
    }

    private var backup: some View {
        Section {
            Button(action: exportBackup) {
                settingsLabel("Export Library", icon: "square.and.arrow.up")
            }

            Button {
                Haptics.shared.vibrateIfEnabled()
                isImportingBackup = true
            } label: {
                settingsLabel("Restore from Backup", icon: "square.and.arrow.down")
            }
        } header: {
            Text("Backup")
        } footer: {
            Text("Save your prompts, favorite prompts, categories and chats to a file, then restore them on any device. Restoring adds to your library and never deletes anything.")
        }
        .listRowBackground(AIStudioPalette.surface)
    }

    private var privacy: some View {
        Section("Privacy") {
            if consent.privacyOptionsRequired {
                Button {
                    consent.presentPrivacyOptions()
                } label: {
                    settingsLabel("Privacy Settings", icon: "hand.raised")
                }
            }

            Button {
                if let url = URL(string: "https://apps-bay.github.io/Apps-Bay-Website/privacy/") {
                    openURL(url)
                }
            } label: {
                HStack {
                    settingsLabel("Privacy Policy", icon: "lock.shield")
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .listRowBackground(AIStudioPalette.surface)
    }

    private func settingsLabel(_ title: LocalizedStringKey, icon: String) -> some View {
        Label {
            Text(title)
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(AIStudioPalette.accentInk)
        }
    }

    private func forgetFilledInBlanks() {
        Haptics.shared.vibrateIfEnabled()
        PromptVariableMemory.clear()
        backupMessage = BackupMessage(
            title: String(localized: "Filled-In Blanks Cleared"),
            message: String(localized: "Blanks will start empty until you fill them in again.")
        )
    }

    private func exportBackup() {
        Haptics.shared.vibrateIfEnabled()
        do {
            let data = try LibraryBackup.make(database: database).encoded()
            backupDocument = LibraryBackupDocument(data: data)
            isExportingBackup = true
        } catch {
            backupMessage = BackupMessage(title: String(localized: "Export Failed"), message: error.localizedDescription)
        }
    }

    private func readBackup(at url: URL) {
        let isAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        do {
            let fileSize = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard fileSize <= Self.maxBackupFileSize else { throw LibraryBackup.BackupError.notABackup }
            pendingRestore = try LibraryBackup.decode(Data(contentsOf: url))
        } catch {
            backupMessage = BackupMessage(title: String(localized: "Restore Failed"), message: error.localizedDescription)
        }
    }

    private func restore(_ backup: LibraryBackup) {
        do {
            let summary = try backup.restore(into: database)
            backupMessage = BackupMessage(
                title: String(localized: "Restore Complete"),
                message: String(localized: "\(summary.added) items added, \(summary.updated) updated.")
            )
            WidgetSnapshotWriter.update(database: database)
            Task {
                await SpotlightIndexer.update()
            }
        } catch {
            backupMessage = BackupMessage(title: String(localized: "Restore Failed"), message: error.localizedDescription)
        }
    }
}
