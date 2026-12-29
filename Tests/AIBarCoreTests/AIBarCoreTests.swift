import Foundation
import Testing
@testable import AIBarCore

@Suite("AIBarCore Provider & Template Tests")
struct AIBarCoreTests {
    @Test("Claude OAuth response parses 5h, 7d, model-scoped limits, extra usage, and plan tiers")
    func testClaudeOAuthParsing() throws {
        let payload = """
        {
          "five_hour": { "utilization": 62.5, "resets_at": "2026-12-29T14:00:00Z" },
          "seven_day": { "utilization": 34.0, "resets_at": "2027-01-03T00:00:00Z" },
          "limits": [
            {
              "kind": "weekly_scoped",
              "percent": 19.0,
              "resets_at": "2027-01-03T00:00:00Z",
              "scope": { "model": { "display_name": "Sonnet" } }
            }
          ],
          "extra_usage": {
            "is_enabled": true,
            "currency": "USD",
            "decimal_places": 2,
            "used_credits": 1450,
            "monthly_limit": 5000
          }
        }
        """
        let profile = ClaudeProvider.ClaudeProfileData(
            email: "dev@acme.com",
            organizationName: "Acme",
            organizationType: "claude_max",
            rateLimitTier: "default_claude_max_20x"
        )
        let snap = try ClaudeProvider.parseOAuthUsageResponse(
            data: Data(payload.utf8),
            profile: profile,
            accountId: UUID(),
            source: "OAuth"
        )

        #expect(snap.detectedPlan == .claudeMax20x)
        #expect(snap.accountEmail == "dev@acme.com")
        #expect(snap.windows.count == 3)
        #expect(snap.primaryWindow?.usedPercent == 62.5)
        #expect(snap.secondaryWindow?.usedPercent == 34.0)
        #expect(snap.windows.last?.label == "Sonnet 7d")
        #expect(snap.spend?.spentAmount == 14.50)
        #expect(snap.spend?.limitAmount == 50.0)
    }

    @Test("Codex wham/usage response parses plan tiers, windows, Codex Spark, and credits")
    func testCodexWhamParsing() throws {
        let payload = """
        {
          "plan_type": "team",
          "email": "me@team.dev",
          "rate_limit": {
            "primary_window": { "used_percent": 45, "reset_at": 1800000000, "limit_window_seconds": 18000 },
            "secondary_window": { "used_percent": 18, "reset_at": 1800500000, "limit_window_seconds": 604800 }
          },
          "additional_rate_limits": [
            {
              "limit_name": "Codex Spark",
              "rate_limit": {
                "primary_window": { "used_percent": 12, "reset_at": 1800000000, "limit_window_seconds": 18000 }
              }
            }
          ],
          "credits": { "balance": 24.75, "unlimited": false }
        }
        """
        let snap = try CodexProvider.parseWhamUsageResponse(
            data: Data(payload.utf8),
            accountId: UUID(),
            emailHint: nil,
            source: "Codex CLI OAuth"
        )

        #expect(snap.detectedPlan == .codexTeam)
        #expect(snap.accountEmail == "me@team.dev")
        #expect(snap.windows.count == 3)
        #expect(snap.primaryWindow?.usedPercent == 45)
        #expect(snap.secondaryWindow?.usedPercent == 18)
        #expect(snap.windows[2].label == "Codex Spark")
        #expect(snap.spend?.remainingBalance == 24.75)
    }

    @Test("Gemini quota buckets group Pro and Flash and compute used percent")
    func testGeminiQuotaParsing() throws {
        let payload = """
        {
          "buckets": [
            { "modelId": "gemini-2.5-pro", "remainingFraction": 0.72, "resetTime": "2026-12-30T00:00:00Z" },
            { "modelId": "gemini-2.5-pro-preview", "remainingFraction": 0.65, "resetTime": "2026-12-30T00:00:00Z" },
            { "modelId": "gemini-2.5-flash", "remainingFraction": 0.91, "resetTime": "2026-12-30T00:00:00Z" }
          ]
        }
        """
        let (plan, raw) = GeminiProvider.detectTier(tierId: "google_ai_ultra", tierName: "Google AI Ultra")
        let snap = try GeminiProvider.parseQuotaResponse(
            data: Data(payload.utf8),
            accountId: UUID(),
            plan: plan,
            planRaw: raw,
            email: "user@gmail.com",
            project: "gen-lang-client-123",
            source: "Gemini CLI"
        )

        #expect(snap.detectedPlan == .geminiAIUltra)
        #expect(snap.windows.count == 2)
        #expect(snap.windows[0].label == "Gemini Pro")
        #expect(Int(snap.windows[0].usedPercent.rounded()) == 35)
        #expect(snap.windows[1].label == "Gemini Flash")
        #expect(Int(snap.windows[1].usedPercent.rounded()) == 9)
    }

    @Test("Gemini Web GraphQL strips anti-XSSI prefix and parses deferred array chunks")
    func testGeminiWebParsing() throws {
        let payload = """
        )]}'
        [
          { "data": { "viewer": { "status": "ok" } } },
          {
            "data": {
              "viewer": {
                "if_can_see_usage_limits": {
                  "rpcs": {
                    "getUsageInfo": {
                      "subscriptionTier": "GOOGLE_AI_PRO",
                      "pools": [
                        { "poolType": "GXU_FIVE_HOURLY", "percentageUsed": 0.42, "gxu": { "windowRefreshesAt": "2026-12-29T16:00:00Z" } },
                        { "poolType": "GXU_WEEKLY", "percentageUsed": 0.15, "gxu": { "windowRefreshesAt": "2027-01-04T00:00:00Z" } }
                      ]
                    }
                  }
                }
              }
            }
          }
        ]
        """
        let snap = try GeminiProvider.parseGeminiWebResponse(data: Data(payload.utf8), accountId: UUID())
        #expect(snap.detectedPlan == .geminiAIPro)
        #expect(snap.windows.count == 2)
        #expect(Int(snap.primaryWindow?.usedPercent ?? 0) == 42)
        #expect(Int(snap.secondaryWindow?.usedPercent ?? 0) == 15)
    }

    @Test("TemplateFormatter substitutes all custom format tokens and respects privacy mode")
    func testTemplateFormatter() {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let account = AccountConfig(
            provider: .claude,
            customName: "회사 Claude Max",
            shortLabel: "회사C",
            planOverride: .claudeMax20x,
            sortOrder: 0
        )
        let snap = UsageSnapshot(
            accountId: account.id,
            provider: .claude,
            detectedPlan: .claudeMax20x,
            windows: [
                UsageWindow(id: "5h", kind: .session5h, label: "5h", usedPercent: 80, resetsAt: now.addingTimeInterval(2 * 3600 + 30 * 60)),
                UsageWindow(id: "7d", kind: .weekly7d, label: "7d", usedPercent: 35, resetsAt: now.addingTimeInterval(3 * 86400))
            ],
            spend: SpendSummary(spentAmount: 12.5)
        )

        var settings = AppSettings(language: .korean, privacyMode: false)
        let formatted = TemplateFormatter.format(
            pattern: "{dot} {short} {5h}%/{wk}% ({reset}) {plan} {cost}",
            account: account,
            snapshot: snap,
            settings: settings,
            now: now
        )
        #expect(formatted == "◐ 회사C 80%/35% (2h 30m) Max 20x $12.5")

        settings.privacyMode = true
        let masked = TemplateFormatter.format(
            pattern: "{name} {5h_rem}%",
            account: account,
            snapshot: snap,
            settings: settings,
            now: now
        )
        #expect(masked == "Claude #1 20%")
    }

    @Test("QuotaNotificationEvaluator emits warning, critical, and reset alerts without duplicates")
    func testNotificationEvaluator() {
        let now = Date()
        let reset = now.addingTimeInterval(7200)
        let account = AccountConfig(provider: .codex, customName: "Work Codex")
        let settings = AppSettings(
            language: .english,
            notificationsEnabled: true,
            warningThresholdPercent: 75,
            criticalThresholdPercent: 90,
            notifyOnReset: true
        )

        var evaluator = QuotaNotificationEvaluator()

        let warnSnap = UsageSnapshot(
            accountId: account.id,
            provider: .codex,
            windows: [UsageWindow(id: "p", kind: .session5h, label: "5h", usedPercent: 78, resetsAt: reset)]
        )
        let events1 = evaluator.evaluate(account: account, previous: nil, current: warnSnap, settings: settings)
        #expect(events1.count == 1)
        #expect(events1[0].isCritical == false)

        // Duplicate poll should not re-notify
        let eventsDup = evaluator.evaluate(account: account, previous: warnSnap, current: warnSnap, settings: settings)
        #expect(eventsDup.isEmpty)

        // Crossing critical emits critical alert
        let critSnap = UsageSnapshot(
            accountId: account.id,
            provider: .codex,
            windows: [UsageWindow(id: "p", kind: .session5h, label: "5h", usedPercent: 92, resetsAt: reset)]
        )
        let eventsCrit = evaluator.evaluate(account: account, previous: warnSnap, current: critSnap, settings: settings)
        #expect(eventsCrit.count == 1)
        #expect(eventsCrit[0].isCritical == true)

        // Dropping to 2% after reset emits reset notification
        let resetSnap = UsageSnapshot(
            accountId: account.id,
            provider: .codex,
            windows: [UsageWindow(id: "p", kind: .session5h, label: "5h", usedPercent: 2, resetsAt: reset.addingTimeInterval(18000))]
        )
        let eventsReset = evaluator.evaluate(account: account, previous: critSnap, current: resetSnap, settings: settings)
        #expect(eventsReset.count == 1)
        #expect(eventsReset[0].title.contains("Reset"))
    }

    @Test("All 3 providers expose all expected plan tiers")
    func testProviderPlanCoverage() {
        #expect(AIProvider.claude.availablePlans.contains(.claudeFree))
        #expect(AIProvider.claude.availablePlans.contains(.claudePro))
        #expect(AIProvider.claude.availablePlans.contains(.claudeMax5x))
        #expect(AIProvider.claude.availablePlans.contains(.claudeMax20x))
        #expect(AIProvider.claude.availablePlans.contains(.claudeTeam))
        #expect(AIProvider.claude.availablePlans.contains(.claudeEnterprise))
        #expect(AIProvider.claude.availablePlans.contains(.claudeAPI))

        #expect(AIProvider.codex.availablePlans.contains(.codexFree))
        #expect(AIProvider.codex.availablePlans.contains(.codexPlus))
        #expect(AIProvider.codex.availablePlans.contains(.codexPro))
        #expect(AIProvider.codex.availablePlans.contains(.codexTeam))
        #expect(AIProvider.codex.availablePlans.contains(.codexEnterprise))
        #expect(AIProvider.codex.availablePlans.contains(.codexAPI))

        #expect(AIProvider.gemini.availablePlans.contains(.geminiFree))
        #expect(AIProvider.gemini.availablePlans.contains(.geminiAIPro))
        #expect(AIProvider.gemini.availablePlans.contains(.geminiAIUltra))
        #expect(AIProvider.gemini.availablePlans.contains(.geminiWorkspace))
        #expect(AIProvider.gemini.availablePlans.contains(.geminiCodeAssistStandard))
        #expect(AIProvider.gemini.availablePlans.contains(.geminiCodeAssistEnterprise))
        #expect(AIProvider.gemini.availablePlans.contains(.geminiAPI))
    }

    @Test("Claude multi-org selection distinguishes Personal, Team, and API Console orgs by scopeIdentifier")
    func testClaudeMultiOrgSelection() {
        let orgs: [[String: Any]] = [
            ["uuid": "org-personal-1", "name": "Personal", "capabilities": ["chat"], "billing_type": "claude_max"],
            ["uuid": "org-work-2", "name": "Acme Engineering", "capabilities": ["chat"], "billing_type": "claude_team"],
            ["uuid": "org-console-3", "name": "Acme API", "capabilities": ["api"]]
        ]

        // Default chat selection picks personal chat org
        let def = ClaudeProvider.selectOrganization(from: orgs, preferredScope: nil, requireAPICapability: false)
        #expect(def?["uuid"] as? String == "org-personal-1")

        // Explicit scope UUID picks Work Team org even under the same login
        let team = ClaudeProvider.selectOrganization(from: orgs, preferredScope: "org-work-2", requireAPICapability: false)
        #expect(team?["uuid"] as? String == "org-work-2")

        // Name match also works
        let byName = ClaudeProvider.selectOrganization(from: orgs, preferredScope: "Acme Engineering", requireAPICapability: false)
        #expect(byName?["uuid"] as? String == "org-work-2")

        // API capability selection picks Console API org
        let api = ClaudeProvider.selectOrganization(from: orgs, preferredScope: nil, requireAPICapability: true)
        #expect(api?["uuid"] as? String == "org-console-3")
    }

    @Test("Two accounts of the same provider track independent notifications and templates")
    func testSameProviderMultiAccountIsolation() {
        let now = Date()
        let reset = now.addingTimeInterval(3600)
        let workClaude = AccountConfig(provider: .claude, customName: "회사 Claude Team", shortLabel: "회사C", planOverride: .claudeTeam, sortOrder: 0)
        let personalClaude = AccountConfig(provider: .claude, customName: "개인 Claude Max", shortLabel: "개인C", planOverride: .claudeMax20x, sortOrder: 1)

        let snapWork = UsageSnapshot(
            accountId: workClaude.id,
            provider: .claude,
            detectedPlan: .claudeTeam,
            windows: [UsageWindow(id: "5h", kind: .session5h, label: "5h", usedPercent: 85, resetsAt: reset)]
        )
        let snapPersonal = UsageSnapshot(
            accountId: personalClaude.id,
            provider: .claude,
            detectedPlan: .claudeMax20x,
            windows: [UsageWindow(id: "5h", kind: .session5h, label: "5h", usedPercent: 20, resetsAt: reset)]
        )

        var evaluator = QuotaNotificationEvaluator()
        let settings = AppSettings(language: .korean, notificationsEnabled: true, warningThresholdPercent: 75, criticalThresholdPercent: 90)

        let eWork = evaluator.evaluate(account: workClaude, previous: nil, current: snapWork, settings: settings)
        let ePersonal = evaluator.evaluate(account: personalClaude, previous: nil, current: snapPersonal, settings: settings)
        #expect(eWork.count == 1)
        #expect(ePersonal.isEmpty)

        // Both format cleanly with their own custom names and detected plans
        let fWork = TemplateFormatter.format(pattern: "{short} {plan} {5h}%", account: workClaude, snapshot: snapWork, settings: settings, now: now)
        let fPersonal = TemplateFormatter.format(pattern: "{short} {plan} {5h}%", account: personalClaude, snapshot: snapPersonal, settings: settings, now: now)
        #expect(fWork == "회사C Team 85%")
        #expect(fPersonal == "개인C Max 20x 20%")
    }

    @Test("Legacy dual_window menuBarTemplate migrates cleanly to miniBar")
    func testLegacyDualWindowMigration() throws {
        let json = Data(#""dual_window""#.utf8)
        let decoded = try JSONDecoder().decode(MenuBarTemplate.self, from: json)
        #expect(decoded == .miniBar)
        #expect(MenuBarTemplate.allCases.count == 6)
    }
}
