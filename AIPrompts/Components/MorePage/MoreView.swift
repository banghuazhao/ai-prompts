//
//  MoreView.swift
//  AIPrompts
//
//  Created by Lulin Yang on 2025/7/18.
//

import Dependencies
import MoreApps
import SharingGRDB
import SwiftUI
import OSLog

private let logger = Logger(subsystem: "AIPrompts", category: "Feedback")

@Observable
@MainActor
class MeViewModel: HashableObject {
    @ObservationIgnored
    @Shared(.appStorage("userName")) var userName: String = String(localized: "Your Name")
    @ObservationIgnored
    @Shared(.appStorage("userAvatar")) var userAvatar: String = "😀"

    @ObservationIgnored
    @Dependency(\.purchaseManager) var purchaseManager

    @ObservationIgnored
    @FetchOne(Prompt.count()) var promptsCount = 0

    @ObservationIgnored
    @FetchOne(VibePrompt.count()) var vibePromptsCount = 0

    var showPurchaseSheet = false
    var showEmojiPicker = false

    var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    func onTapRateUs(openURL: OpenURLAction) {
        if let url = URL(string: "https://itunes.apple.com/app/id\(Constants.AppID.thisAppID)?action=write-review") {
            openURL(url)
        }
    }

    func onTapFeedback(openURL: OpenURLAction) {
        let email = SupportEmail()
        email.send(openURL: openURL)
    }

    func onTapCheckForUpdates(openURL: OpenURLAction) {
        if let url = URL(string: "https://apps.apple.com/app/id\(Constants.AppID.thisAppID)") {
            openURL(url)
        }
    }

    func onTapShareApp() -> URL? {
        URL(string: "https://itunes.apple.com/app/id\(Constants.AppID.thisAppID)")
    }

    func onTapEmojiPicker() {
        showEmojiPicker = true
    }

    var isPremiumUser: Bool {
        purchaseManager.isPremiumUserPurchased
    }

    func onTapPurchase() {
        showPurchaseSheet = true
    }
}

struct MoreView: View {
    @State private var model = MeViewModel()
    @Environment(\.openURL) private var openURL
    @FocusState private var isNameFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    meSection
                    moreFeatureView
                    othersView
                    appInfo
                }
                .padding(16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AIStudioPalette.canvas.ignoresSafeArea())
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $model.showPurchaseSheet) {
                PurchaseSheet()
            }
        }
    }

    private var meSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    Haptics.shared.vibrateIfEnabled()
                    model.onTapEmojiPicker()
                } label: {
                    Text(model.userAvatar)
                        .font(.system(size: 28))
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choose your avatar")
                .accessibilityValue(model.userAvatar)
                .sheet(isPresented: $model.showEmojiPicker) {
                    EmojiPickerView(selectedEmoji: Binding(model.$userAvatar), title: String(localized: "Choose your avatar"))
                        .presentationDetents([.medium])
                        .presentationDragIndicator(.visible)
                }

                TextField(
                    "Your Name",
                    text: Binding(model.$userName),
                    prompt: Text("Your Name").foregroundStyle(.white.opacity(0.9))
                )
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .tint(.white)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($isNameFocused)
                .accessibilityLabel("Your Name")

                Button {
                    isNameFocused = true
                } label: {
                    Image(systemName: "pencil")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    collectionStats
                }
                .fixedSize(horizontal: true, vertical: false)

                VStack(alignment: .leading, spacing: 8) {
                    collectionStats
                }
            }
            .font(.subheadline.weight(.medium).monospacedDigit())
            .foregroundStyle(.white.opacity(0.9))

            // Premium removes ads, and the Mac app has none, so Mac doesn't offer the upgrade.
            if !model.isPremiumUser, AdManager.isSupported {
                Button {
                    Haptics.shared.vibrateIfEnabled()
                    model.onTapPurchase()
                } label: {
                    Label("Upgrade to Premium", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AIStudioPalette.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(.white, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            } else if model.isPremiumUser {
                Label("Welcome, Premium user!", systemImage: "crown.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AIStudioPalette.heroGradient, in: RoundedRectangle(cornerRadius: 22))
    }

    @ViewBuilder
    private var collectionStats: some View {
        Text("Prompts (\(model.promptsCount))")
        Text("Vibe Prompts (\(model.vibePromptsCount))")
    }

    private var moreFeatureView: some View {
        actionGroup("Explore") {
            NavigationLink(destination: SettingView()) {
                moreItem("Settings", icon: "gearshape")
            }
            rowDivider
            NavigationLink(destination: ContextEngineeringInfoView()) {
                moreItem("Context Engineering", icon: "brain.head.profile")
            }
            rowDivider
            NavigationLink(destination: PromptEngineeringBestPracticesView()) {
                moreItem("Prompt Engineering", icon: "lightbulb")
            }
        }
    }

    private var othersView: some View {
        actionGroup("Connect") {
            NavigationLink(destination: MoreAppsView()) {
                moreItem("More Apps", icon: "square.grid.2x2")
            }
            rowDivider
            Button {
                model.onTapRateUs(openURL: openURL)
            } label: {
                moreItem("Rate Us", icon: "star", trailingIcon: "arrow.up.right")
            }
            rowDivider
            Button {
                model.onTapFeedback(openURL: openURL)
            } label: {
                moreItem("Feedback", icon: "envelope", trailingIcon: "arrow.up.right")
            }
            if let appURL = model.onTapShareApp() {
                rowDivider
                ShareLink(item: appURL) {
                    moreItem("Share App", icon: "square.and.arrow.up", trailingIcon: nil)
                }
            }
        }
    }

    private func actionGroup<Content: View>(
        _ title: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.headline, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0, content: content)
                .buttonStyle(.plain)
                .background(AIStudioPalette.surface, in: RoundedRectangle(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(AIStudioPalette.border)
                        .allowsHitTesting(false)
                }
        }
    }

    private var rowDivider: some View {
        Divider()
            .padding(.leading, 54)
    }

    private func moreItem(_ title: LocalizedStringKey, icon: String, trailingIcon: String? = "chevron.forward") -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .foregroundStyle(AIStudioPalette.accentInk)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(.primary)
            Spacer(minLength: 4)
            if let trailingIcon {
                Image(systemName: trailingIcon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 48)
        .contentShape(.rect)
    }

    private var appInfo: some View {
        Button {
            model.onTapCheckForUpdates(openURL: openURL)
        } label: {
            Text("Version \(model.appVersion) · Check for Updates")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(AIStudioPalette.accentInk)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    MoreView()
}

struct SupportEmail {
    let toAddress = "appsbayarea@gmail.com"
    let subject: String = String(localized: "\("AI Prompts") - \("Feedback")")
    var body: String { """
      Application Name: \(Bundle.main.infoDictionary?["CFBundleName"] as? String ?? "Unknown")
      iOS Version: \(UIDevice.current.systemVersion)
      Device Model: \(UIDevice.current.model)
      App Version: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "no app version")
      App Build: \(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "no app build version")

      \(String(localized: "Please describe your issue below"))
      ------------------------------------

    """ }

    /// Query items escape `&`, `=` and `#`, so any text in the subject or body keeps the link intact.
    var url: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = toAddress
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body),
        ]
        // `+` is legal in a query but some mail apps read it as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url
    }

    func send(openURL: OpenURLAction) {
        guard let url else { return }
        openURL(url) { accepted in
            if !accepted { // e.g. Simulator
                logger.info("Device can't send email (for example, the Simulator)")
            }
        }
    }
}
