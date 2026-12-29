import Foundation

public struct DiscoveredAccountCandidate: Sendable, Equatable {
    public var provider: AIProvider
    public var suggestedName: String
    public var shortLabel: String
    public var planHint: PlanTier?
    public var auth: AccountAuthConfig
    public var detail: String

    public init(
        provider: AIProvider,
        suggestedName: String,
        shortLabel: String,
        planHint: PlanTier? = nil,
        auth: AccountAuthConfig,
        detail: String
    ) {
        self.provider = provider
        self.suggestedName = suggestedName
        self.shortLabel = shortLabel
        self.planHint = planHint
        self.auth = auth
        self.detail = detail
    }
}

public enum LocalAccountDiscovery {
    public static func scan(
        keychain: KeychainStore = .shared,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> [DiscoveredAccountCandidate] {
        var found: [DiscoveredAccountCandidate] = []
        let fm = FileManager.default

        // 1. Default local CLI/Keychain credentials
        let claudeDir = homeDirectory.appendingPathComponent(".claude").path
        if ClaudeProvider.readCredentialsFile(directory: claudeDir) != nil
            || keychain.readExternalGenericPassword(service: "Claude Code-credentials") != nil {
            found.append(DiscoveredAccountCandidate(
                provider: .claude,
                suggestedName: "Claude (Local)",
                shortLabel: "Claude",
                auth: AccountAuthConfig(kind: .localAuto),
                detail: "~/.claude / Keychain"
            ))
        }

        let codexDir = homeDirectory.appendingPathComponent(".codex").path
        if (try? CodexProvider.readAuthJSON(directory: codexDir)) != nil {
            found.append(DiscoveredAccountCandidate(
                provider: .codex,
                suggestedName: "Codex (Local)",
                shortLabel: "Codex",
                auth: AccountAuthConfig(kind: .localAuto),
                detail: "~/.codex/auth.json"
            ))
        }

        let geminiDir = homeDirectory.appendingPathComponent(".gemini").path
        if (try? GeminiProvider.readOAuthCreds(directory: geminiDir)) != nil {
            found.append(DiscoveredAccountCandidate(
                provider: .gemini,
                suggestedName: "Gemini (Local)",
                shortLabel: "Gemini",
                auth: AccountAuthConfig(kind: .localAuto),
                detail: "~/.gemini/oauth_creds.json"
            ))
        }

        // 2. Custom environment-configured profile directories (e.g. CLAUDE_CONFIG_DIR, CODEX_HOME, GEMINI_CLI_HOME)
        if let customClaude = environment["CLAUDE_CONFIG_DIR"], !customClaude.isEmpty,
           ParsingHelpers.expandTilde(customClaude) != claudeDir,
           ClaudeProvider.readCredentialsFile(directory: customClaude) != nil {
            let label = URL(fileURLWithPath: customClaude).lastPathComponent
            found.append(DiscoveredAccountCandidate(
                provider: .claude,
                suggestedName: "Claude (\(label))",
                shortLabel: String(label.prefix(4)),
                auth: AccountAuthConfig(kind: .customProfilePath, profilePath: customClaude),
                detail: customClaude
            ))
        }

        if let customCodex = environment["CODEX_HOME"], !customCodex.isEmpty,
           ParsingHelpers.expandTilde(customCodex) != codexDir,
           (try? CodexProvider.readAuthJSON(directory: customCodex)) != nil {
            let label = URL(fileURLWithPath: customCodex).lastPathComponent
            found.append(DiscoveredAccountCandidate(
                provider: .codex,
                suggestedName: "Codex (\(label))",
                shortLabel: String(label.prefix(4)),
                auth: AccountAuthConfig(kind: .customProfilePath, profilePath: customCodex),
                detail: customCodex
            ))
        }

        if let customGemini = environment["GEMINI_CLI_HOME"], !customGemini.isEmpty,
           ParsingHelpers.expandTilde(customGemini) != geminiDir,
           (try? GeminiProvider.readOAuthCreds(directory: customGemini)) != nil {
            let label = URL(fileURLWithPath: customGemini).lastPathComponent
            found.append(DiscoveredAccountCandidate(
                provider: .gemini,
                suggestedName: "Gemini (\(label))",
                shortLabel: String(label.prefix(4)),
                auth: AccountAuthConfig(kind: .customProfilePath, profilePath: customGemini),
                detail: customGemini
            ))
        }

        // 3. Multi-profile sibling directories in ~ and ~/.config
        let scanRoots: [(dir: URL, prefixDisplay: String)] = [
            (homeDirectory, "~"),
            (homeDirectory.appendingPathComponent(".config", isDirectory: true), "~/.config")
        ]

        for root in scanRoots {
            guard let entries = try? fm.contentsOfDirectory(atPath: root.dir.path) else { continue }
            for entry in entries.sorted() {
                let fullPath = root.dir.appendingPathComponent(entry).path
                let displayPath = "\(root.prefixDisplay)/\(entry)"

                if (entry.hasPrefix(".claude-") || entry.hasPrefix("claude-")),
                   ClaudeProvider.readCredentialsFile(directory: fullPath) != nil {
                    let suffix = entry.replacingOccurrences(of: ".claude-", with: "").replacingOccurrences(of: "claude-", with: "")
                    found.append(DiscoveredAccountCandidate(
                        provider: .claude,
                        suggestedName: "Claude (\(suffix))",
                        shortLabel: String(suffix.prefix(4)),
                        auth: AccountAuthConfig(kind: .customProfilePath, profilePath: displayPath),
                        detail: displayPath
                    ))
                } else if (entry.hasPrefix(".codex-") || entry.hasPrefix("codex-")),
                          (try? CodexProvider.readAuthJSON(directory: fullPath)) != nil {
                    let suffix = entry.replacingOccurrences(of: ".codex-", with: "").replacingOccurrences(of: "codex-", with: "")
                    found.append(DiscoveredAccountCandidate(
                        provider: .codex,
                        suggestedName: "Codex (\(suffix))",
                        shortLabel: String(suffix.prefix(4)),
                        auth: AccountAuthConfig(kind: .customProfilePath, profilePath: displayPath),
                        detail: displayPath
                    ))
                } else if (entry.hasPrefix(".gemini-") || entry.hasPrefix("gemini-")),
                          (try? GeminiProvider.readOAuthCreds(directory: fullPath)) != nil {
                    let suffix = entry.replacingOccurrences(of: ".gemini-", with: "").replacingOccurrences(of: "gemini-", with: "")
                    found.append(DiscoveredAccountCandidate(
                        provider: .gemini,
                        suggestedName: "Gemini (\(suffix))",
                        shortLabel: String(suffix.prefix(4)),
                        auth: AccountAuthConfig(kind: .customProfilePath, profilePath: displayPath),
                        detail: displayPath
                    ))
                }
            }
        }

        // 4. Separate API-plan environment keys (can coexist with subscription plans!)
        if let key = environment["ANTHROPIC_ADMIN_KEY"], !key.isEmpty {
            found.append(DiscoveredAccountCandidate(
                provider: .claude,
                suggestedName: "Claude API (Env)",
                shortLabel: "C-API",
                planHint: .claudeAPI,
                auth: AccountAuthConfig(kind: .adminOrAPIKey),
                detail: "$ANTHROPIC_ADMIN_KEY"
            ))
        }
        if let key = environment["OPENAI_ADMIN_KEY"], !key.isEmpty {
            found.append(DiscoveredAccountCandidate(
                provider: .codex,
                suggestedName: "OpenAI API (Env)",
                shortLabel: "O-API",
                planHint: .codexAPI,
                auth: AccountAuthConfig(kind: .adminOrAPIKey),
                detail: "$OPENAI_ADMIN_KEY"
            ))
        }
        if let key = environment["GEMINI_API_KEY"], !key.isEmpty {
            found.append(DiscoveredAccountCandidate(
                provider: .gemini,
                suggestedName: "Gemini API (Env)",
                shortLabel: "G-API",
                planHint: .geminiAPI,
                auth: AccountAuthConfig(kind: .adminOrAPIKey),
                detail: "$GEMINI_API_KEY"
            ))
        }

        return found
    }
}
