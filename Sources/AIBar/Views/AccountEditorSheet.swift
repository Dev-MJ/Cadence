import SwiftUI
import AIBarCore

struct AccountEditorSheet: View {
    let store: AppStore
    let existingAccount: AccountConfig?
    let onDismiss: () -> Void

    @State private var provider: AIProvider
    @State private var customName: String
    @State private var shortLabel: String
    @State private var accentColor: AccountColor
    @State private var planOverride: PlanTier?
    @State private var authKind: AuthMethodKind
    @State private var secretInput: String
    @State private var profilePath: String
    @State private var scopeIdentifier: String
    @State private var monthlyBudgetText: String
    @State private var pinnedToMenuBar: Bool
    @State private var templateOverride: MenuBarTemplate?
    @State private var showingBrowserLogin = false
    @State private var browserCapturedSession = false
    @State private var discoveredClaudeOrgs: [ClaudeProvider.ClaudeOrganizationSummary] = []

    init(store: AppStore, existingAccount: AccountConfig?, onDismiss: @escaping () -> Void) {
        self.store = store
        self.existingAccount = existingAccount
        self.onDismiss = onDismiss

        let acc = existingAccount
        let initialProvider = acc?.provider ?? .claude
        let hasExistingLocalAuto = store.accounts.contains {
            $0.provider == initialProvider && $0.auth.kind == .localAuto && $0.id != acc?.id
        }
        self.provider = initialProvider
        self.customName = acc?.customName ?? ""
        self.shortLabel = acc?.shortLabel ?? ""
        self.accentColor = acc?.accentColor ?? initialProvider.defaultAccent
        self.planOverride = acc?.planOverride
        if let existingKind = acc?.auth.kind {
            self.authKind = existingKind == .demo ? .localAuto : existingKind
        } else {
            // Smart default for 2nd+ account of the same provider: use isolated Browser Login
            self.authKind = hasExistingLocalAuto ? .sessionCookie : .localAuto
        }
        self.secretInput = ""
        self.profilePath = acc?.auth.profilePath ?? ""
        self.scopeIdentifier = acc?.auth.scopeIdentifier ?? ""
        self.monthlyBudgetText = acc?.auth.monthlyBudgetUSD.map { String(format: "%.0f", $0) } ?? ""
        self.pinnedToMenuBar = acc?.pinnedToMenuBar ?? true
        self.templateOverride = acc?.menuBarTemplateOverride
    }

    var body: some View {
        let lang = store.settings.language
        VStack(spacing: 0) {
            // Title bar
            HStack {
                Text(existingAccount == nil ? L10n.t(.addAccount, lang: lang) : L10n.t(.editAccount, lang: lang))
                    .font(.headline)
                Spacer()
                ProviderBadgeView(provider: provider, accent: accentColor, size: 22)
            }
            .padding()

            Divider()

            Form {
                Section {
                    Picker(L10n.t(.providerLabel, lang: lang), selection: $provider) {
                        ForEach(AIProvider.allCases) { p in
                            Text("\(p.displayName) (\(p.companyName))").tag(p)
                        }
                    }
                    .onChange(of: provider) { _, newValue in
                        if existingAccount == nil {
                            accentColor = newValue.defaultAccent
                            let alreadyHasLocal = store.accounts.contains {
                                $0.provider == newValue && $0.auth.kind == .localAuto
                            }
                            authKind = alreadyHasLocal ? .sessionCookie : .localAuto
                        }
                        if let planOverride, planOverride.provider != newValue {
                            self.planOverride = nil
                        }
                        discoveredClaudeOrgs = []
                    }

                    TextField(L10n.t(.customNameLabel, lang: lang), text: $customName, prompt: Text(L10n.t(.customNamePlaceholder, lang: lang)))
                    TextField(L10n.t(.shortLabelLabel, lang: lang), text: $shortLabel, prompt: Text(L10n.t(.shortLabelPlaceholder, lang: lang)))

                    HStack {
                        Text(L10n.t(.accentColorLabel, lang: lang))
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(AccountColor.allCases) { col in
                                Button {
                                    accentColor = col
                                } label: {
                                    Circle()
                                        .fill(col.swiftUIColor)
                                        .frame(width: 18, height: 18)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(.white, lineWidth: accentColor == col ? 2 : 0)
                                        )
                                        .shadow(radius: accentColor == col ? 2 : 0)
                                }
                                .buttonStyle(.plain)
                                .help(L10n.t(col.labelKey, lang: lang))
                            }
                        }
                    }

                    Picker(L10n.t(.planOverrideLabel, lang: lang), selection: $planOverride) {
                        Text(L10n.t(.planAutoDetect, lang: lang)).tag(PlanTier?.none)
                        ForEach(provider.availablePlans) { tier in
                            Text(tier.displayName).tag(PlanTier?.some(tier))
                        }
                    }
                }

                Section {
                    Picker(L10n.t(.authMethodLabel, lang: lang), selection: $authKind) {
                        Text(L10n.t(.authLocalAuto, lang: lang)).tag(AuthMethodKind.localAuto)
                        Text(L10n.t(.authCustomProfile, lang: lang)).tag(AuthMethodKind.customProfilePath)
                        Text(L10n.t(.authOAuthToken, lang: lang)).tag(AuthMethodKind.oauthToken)
                        Text(L10n.t(.authSessionCookie, lang: lang)).tag(AuthMethodKind.sessionCookie)
                        Text(L10n.t(.authAPIKey, lang: lang)).tag(AuthMethodKind.adminOrAPIKey)
                    }

                    if authKind == .localAuto && hasOtherLocalAutoForProvider {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(L10n.t(.duplicateLocalAutoWarning, lang: lang))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if authKind == .customProfilePath {
                        TextField(
                            L10n.t(.profilePathLabel, lang: lang),
                            text: $profilePath,
                            prompt: Text(defaultProfilePlaceholder)
                        )
                    }

                    if authKind == .sessionCookie {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Button {
                                    showingBrowserLogin = true
                                } label: {
                                    Label(L10n.t(.loginInBrowserButton, lang: lang), systemImage: "globe")
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)

                                if browserCapturedSession {
                                    Label(L10n.t(.browserLoginCapturedBadge, lang: lang), systemImage: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.green)
                                }
                            }

                            if provider == .claude && discoveredClaudeOrgs.count > 1 {
                                Picker(L10n.t(.claudeOrgPickerLabel, lang: lang), selection: $scopeIdentifier) {
                                    Text(L10n.t(.claudeOrgAutoFirst, lang: lang)).tag("")
                                    ForEach(discoveredClaudeOrgs) { org in
                                        Text(org.displayLabel).tag(org.uuid)
                                    }
                                }
                                .onChange(of: scopeIdentifier) { _, selectedUUID in
                                    if let org = discoveredClaudeOrgs.first(where: { $0.uuid == selectedUUID }) {
                                        if org.isAPIOrg {
                                            planOverride = .claudeAPI
                                        }
                                        if customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            customName = "Claude · \(org.name)"
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if authKind == .oauthToken || authKind == .sessionCookie || authKind == .adminOrAPIKey {
                        let hasExisting = existingAccount.map { store.hasSavedSecret(for: $0.id) } ?? false
                        SecureField(
                            L10n.t(.secretInputLabel, lang: lang),
                            text: $secretInput,
                            prompt: Text(hasExisting ? L10n.t(.secretSavedHint, lang: lang) : secretPlaceholder)
                        )
                    }

                    if authKind != .localAuto {
                        TextField(
                            L10n.t(.scopeIdentifierLabel, lang: lang),
                            text: $scopeIdentifier,
                            prompt: Text(scopePlaceholder)
                        )
                    }

                    if authKind == .adminOrAPIKey || planOverride?.isAPIBased == true {
                        TextField(L10n.t(.budgetUSDLabel, lang: lang), text: $monthlyBudgetText, prompt: Text("100"))
                    }
                }

                Section {
                    Toggle(L10n.t(.pinnedToMenuBarLabel, lang: lang), isOn: $pinnedToMenuBar)

                    Picker(L10n.t(.perAccountTemplateLabel, lang: lang), selection: $templateOverride) {
                        Text(L10n.t(.useGlobalTemplate, lang: lang)).tag(MenuBarTemplate?.none)
                        ForEach(MenuBarTemplate.allCases) { tpl in
                            Text(L10n.t(tpl.titleKey, lang: lang)).tag(MenuBarTemplate?.some(tpl))
                        }
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                if let existing = existingAccount {
                    Button(L10n.t(.deleteAccount, lang: lang), role: .destructive) {
                        store.deleteAccount(id: existing.id)
                        onDismiss()
                    }
                }
                Spacer()
                Button(L10n.t(.cancel, lang: lang), action: onDismiss)
                    .keyboardShortcut(.cancelAction)
                Button(L10n.t(.save, lang: lang)) {
                    saveAndClose()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
        }
        .frame(width: 490, height: 560)
        .sheet(isPresented: $showingBrowserLogin) {
            WebLoginSheet(
                target: WebLoginTarget.forAccount(provider: provider, planOverride: planOverride),
                language: lang,
                onCaptured: { cookieHeader in
                    secretInput = cookieHeader
                    browserCapturedSession = true
                    showingBrowserLogin = false
                    if provider == .claude {
                        Task {
                            let claude = ClaudeProvider()
                            if let orgs = try? await claude.fetchWebOrganizations(cookieHeader: cookieHeader) {
                                discoveredClaudeOrgs = orgs
                            }
                        }
                    }
                },
                onCancel: {
                    showingBrowserLogin = false
                }
            )
        }
    }

    private var hasOtherLocalAutoForProvider: Bool {
        store.accounts.contains {
            $0.provider == provider && $0.auth.kind == .localAuto && $0.id != existingAccount?.id
        }
    }

    private var defaultProfilePlaceholder: String {
        switch provider {
        case .claude: "~/.claude-work"
        case .codex: "~/.codex-work"
        case .gemini: "~/.gemini-work"
        }
    }

    private var secretPlaceholder: String {
        switch authKind {
        case .oauthToken: "OAuth access token..."
        case .sessionCookie: "Cookie header (e.g. sessionKey=...)"
        case .adminOrAPIKey:
            switch provider {
            case .claude: "sk-ant-admin..."
            case .codex: "sk-admin-..."
            case .gemini: "AIza..."
            }
        default: ""
        }
    }

    private var scopePlaceholder: String {
        switch provider {
        case .claude: "Organization UUID (optional)"
        case .codex: "ChatGPT-Account-Id or OpenAI Project ID (proj_...)"
        case .gemini: "GCP Project ID or Web slot (/u/1)"
        }
    }

    private func saveAndClose() {
        let trimmedName = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        let budget = Double(monthlyBudgetText.trimmingCharacters(in: .whitespacesAndNewlines))
        let auth = AccountAuthConfig(
            kind: authKind,
            profilePath: profilePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : profilePath.trimmingCharacters(in: .whitespacesAndNewlines),
            scopeIdentifier: scopeIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : scopeIdentifier.trimmingCharacters(in: .whitespacesAndNewlines),
            monthlyBudgetUSD: budget
        )
        let account = AccountConfig(
            id: existingAccount?.id ?? UUID(),
            provider: provider,
            customName: trimmedName,
            shortLabel: shortLabel.trimmingCharacters(in: .whitespacesAndNewlines),
            accentColor: accentColor,
            planOverride: planOverride,
            auth: auth,
            isEnabled: existingAccount?.isEnabled ?? true,
            pinnedToMenuBar: pinnedToMenuBar,
            menuBarTemplateOverride: templateOverride,
            sortOrder: existingAccount?.sortOrder ?? store.accounts.count
        )
        store.upsertAccount(account, newSecret: secretInput)
        onDismiss()
    }
}
