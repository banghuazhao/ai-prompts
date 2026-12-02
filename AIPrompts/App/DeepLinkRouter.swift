//
// Created by Banghua Zhao on 25/09/2026
// Copyright Apps Bay Limited. All rights reserved.
//

import Foundation
import Observation
import SharingGRDB

/// Opens a prompt or the Favorites collection from a widget tap, a Shortcut or Siri.
///
/// URLs look like `aiprompts://prompt/12`, `aiprompts://vibe/3` or `aiprompts://favorites`.
@Observable
@MainActor
final class DeepLinkRouter {
    static let shared = DeepLinkRouter()

    enum Destination: Identifiable {
        case prompt(Prompt)
        case vibePrompt(VibePrompt)
        case favorites

        var id: String {
            switch self {
            case let .prompt(prompt): "prompt-\(prompt.id)"
            case let .vibePrompt(vibePrompt): "vibe-\(vibePrompt.id)"
            case .favorites: "favorites"
            }
        }
    }

    private(set) var pendingDestination: Destination?

    /// App Intents publish a destination for one active window to claim.
    func takePendingDestination() -> Destination? {
        guard let pendingDestination else { return nil }
        self.pendingDestination = nil
        return pendingDestination
    }

    @discardableResult
    func handle(_ url: URL) -> Bool {
        guard let destination = destination(for: url) else { return false }
        pendingDestination = destination
        return true
    }

    /// URL events arrive in a specific window, which presents the resolved destination.
    func destination(for url: URL) -> Destination? {
        guard url.scheme == WidgetShared.urlScheme else { return nil }
        if url.host == "favorites" {
            AppUsage.noteDeepLinkOpened()
            return .favorites
        }
        guard let kind = url.host.flatMap(WidgetPromptItem.Kind.init(rawValue:)),
              let rowID = url.pathComponents.dropFirst().first.flatMap({ Int($0) })
        else { return nil }
        return destination(for: kind, rowID: rowID)
    }

    /// `id` is a `WidgetPromptItem.id` / `PromptEntity.id`, e.g. "prompt-12".
    @discardableResult
    func open(id: String) -> Bool {
        let parts = id.split(separator: "-", maxSplits: 1)
        guard parts.count == 2,
              let kind = WidgetPromptItem.Kind(rawValue: String(parts[0])),
              let rowID = Int(parts[1]),
              let destination = destination(for: kind, rowID: rowID)
        else { return false }
        pendingDestination = destination
        return true
    }

    private func destination(for kind: WidgetPromptItem.Kind, rowID: Int) -> Destination? {
        AppUsage.noteDeepLinkOpened()
        return try? AppDatabase.shared.read { db in
            switch kind {
            case .prompt:
                try Prompt.all.where { $0.id.eq(rowID) }.fetchOne(db).map(Destination.prompt)
            case .vibe:
                try VibePrompt.all.where { $0.id.eq(rowID) }.fetchOne(db).map(Destination.vibePrompt)
            }
        }
    }
}
