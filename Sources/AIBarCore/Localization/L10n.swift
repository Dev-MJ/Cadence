import Foundation

public enum L10nKey: String, Sendable {
    // App & General
    case appTitle
    case refreshNow
    case settings
    case quit
    case addAccount
    case editAccount
    case deleteAccount
    case save
    case cancel
    case done
    case scanLocalAccounts
    case demoMode
    case demoModeDesc
    case privacyMode
    case privacyModeDesc
    case noAccountsTitle
    case noAccountsSubtitle
    case lastUpdated
    case staleBadge
    case authNeeded
    case loading

    // Metrics
    case used
    case remaining
    case resetsIn
    case resetSoon
    case paceFast
    case paceOnTrack
    case paceRelaxed
    case spendLabel
    case planLabel
    case primaryWindow
    case weeklyWindow

    // Tabs
    case displaySettings
    case behaviorSettings
    case usageThresholds
    case menuBarLayout
    case dashboardLayout
    case previewDark
    case previewLight
    case moveUp
    case moveDown
    case tabGeneral
    case tabAccounts
    case tabTemplates
    case tabNotifications
    case tabUpdates

    // Templates - Menu Bar
    case tplMiniBar
    case tplMiniBarDesc
    case tplTextPercent
    case tplTextPercentDesc
    case tplRingGauge
    case tplRingGaugeDesc
    case tplDotMetric
    case tplDotMetricDesc
    case tplTimerFocus
    case tplTimerFocusDesc
    case tplCustom
    case tplCustomDesc

    // Templates - Popover
    case popCompactList
    case popCompactListDesc
    case popCardGrid
    case popCardGridDesc
    case popDetailed
    case popDetailedDesc
    case popMinimal
    case popMinimalDesc

    // Exposure Modes
    case modeCombined
    case modeCombinedDesc
    case modeSplit
    case modeSplitDesc

    // Account Form
    case providerLabel
    case customNameLabel
    case customNamePlaceholder
    case shortLabelLabel
    case shortLabelPlaceholder
    case accentColorLabel
    case planOverrideLabel
    case planAutoDetect
    case authMethodLabel
    case authLocalAuto
    case authCustomProfile
    case authOAuthToken
    case authSessionCookie
    case authAPIKey
    case secretInputLabel
    case secretSavedHint
    case loginInBrowserButton
    case browserLoginTitle
    case browserLoginHint
    case browserLoginCaptureNow
    case browserLoginCapturedBadge
    case duplicateLocalAutoWarning
    case claudeOrgPickerLabel
    case claudeOrgAutoFirst
    case profilePathLabel
    case scopeIdentifierLabel
    case budgetUSDLabel
    case pinnedToMenuBarLabel
    case perAccountTemplateLabel
    case useGlobalTemplate

    // Settings
    case languageLabel
    case langSystem
    case langKorean
    case langEnglish
    case metricDisplayLabel
    case refreshIntervalLabel
    case launchAtLoginLabel
    case notificationsEnableLabel
    case warningThresholdLabel
    case criticalThresholdLabel
    case notifyOnResetLabel
    case customFormatLabel
    case customFormatTokensHint
    case livePreviewLabel
    case popoverLivePreviewLabel
    case previewMyAccounts
    case previewSampleData
    case showWeeklyInMenuBarLabel
    case showWeeklyInMenuBarDesc

    // Updates (Sparkle)
    case checkForUpdates
    case updateReadyRestart
    case autoCheckUpdatesLabel
    case autoDownloadUpdatesLabel
    case updateChannelLabel
    case channelStable
    case channelBeta
    case updaterStatusReady
    case updaterStatusUnconfigured
    case currentVersionLabel

    // Colors
    case colorTerracotta
    case colorEmerald
    case colorIndigo
    case colorSky
    case colorAmber
    case colorRose
    case colorViolet
    case colorSlate
}

public enum L10n {
    public static func t(_ key: L10nKey, lang: AppLanguage) -> String {
        lang.resolvedIsKorean ? ko(key) : en(key)
    }

    private static func ko(_ key: L10nKey) -> String {
        switch key {
        case .appTitle: "Cadence"
        case .refreshNow: "새로고침"
        case .settings: "설정"
        case .quit: "종료"
        case .addAccount: "계정 추가"
        case .editAccount: "계정 편집"
        case .deleteAccount: "삭제"
        case .save: "저장"
        case .cancel: "취소"
        case .done: "완료"
        case .scanLocalAccounts: "로컬 계정 자동 감지"
        case .demoMode: "데모 모드"
        case .demoModeDesc: "샘플 Claude · Codex · Gemini 멀티 계정으로 모든 템플릿을 미리 체험합니다"
        case .privacyMode: "프라이버시 모드"
        case .privacyModeDesc: "화면 공유 시 계정 이름과 이메일을 숨깁니다"
        case .noAccountsTitle: "등록된 계정이 없습니다"
        case .noAccountsSubtitle: "로컬 CLI 계정을 자동 감지하거나 새 계정을 추가해 사용량을 확인하세요."
        case .lastUpdated: "업데이트"
        case .staleBadge: "캐시됨"
        case .authNeeded: "인증 필요"
        case .loading: "불러오는 중..."

        case .used: "사용"
        case .remaining: "남음"
        case .resetsIn: "리셋"
        case .resetSoon: "곧 리셋"
        case .paceFast: "빠른 소진"
        case .paceOnTrack: "적정 속도"
        case .paceRelaxed: "여유로움"
        case .spendLabel: "비용"
        case .planLabel: "플랜"
        case .primaryWindow: "세션"
        case .weeklyWindow: "주간"

        case .displaySettings: "언어 및 사용량 표시"
        case .behaviorSettings: "앱 동작"
        case .usageThresholds: "사용량 기준"
        case .menuBarLayout: "메뉴 막대 레이아웃"
        case .dashboardLayout: "대시보드 레이아웃"
        case .previewDark: "다크"
        case .previewLight: "라이트"
        case .moveUp: "위로 이동"
        case .moveDown: "아래로 이동"
        case .tabGeneral: "일반"
        case .tabAccounts: "계정"
        case .tabTemplates: "템플릿"
        case .tabNotifications: "알림"
        case .tabUpdates: "업데이트"

        case .tplMiniBar: "미니 바"
        case .tplMiniBarDesc: "아이콘 + 이름 + 진행률 바 (주간 ON 시 2단 바)"
        case .tplTextPercent: "텍스트 %"
        case .tplTextPercentDesc: "아이콘 + 이름 + 퍼센트 (주간 ON 시 5h/주간)"
        case .tplRingGauge: "링 게이지"
        case .tplRingGaugeDesc: "원형 링 게이지 (주간 ON 시 2중 동심원 링)"
        case .tplDotMetric: "상태 도트"
        case .tplDotMetricDesc: "상태 점(초록/노랑/빨강) + 이름 + 퍼센트"
        case .tplTimerFocus: "리셋 타이머"
        case .tplTimerFocusDesc: "사용률과 리셋까지 남은 시간을 함께 표시"
        case .tplCustom: "커스텀 포맷"
        case .tplCustomDesc: "토큰({5h}, {wk} 등)으로 직접 포맷 구성"

        case .popCompactList: "컴팩트 리스트"
        case .popCompactListDesc: "많은 계정을 한눈에 훑는 고밀도 리스트"
        case .popCardGrid: "카드 그리드"
        case .popCardGridDesc: "프로바이더 컬러와 플랜 배지가 돋보이는 2열 카드"
        case .popDetailed: "상세 분석"
        case .popDetailedDesc: "모든 윈도우 + Pace 예측 + 사용 추세 스파크라인"
        case .popMinimal: "미니멀"
        case .popMinimalDesc: "핵심 수치와 리셋 시간만 정갈하게 표시"

        case .modeCombined: "통합 표시 (서비스별)"
        case .modeCombinedDesc: "같은 AI 서비스의 여러 계정을 서비스당 1개 대표 항목(+N)으로 묶어 표시"
        case .modeSplit: "개별 표시 (전체 계정)"
        case .modeSplitDesc: "메뉴바에 고정한 모든 계정을 각각 나란히 전부 노출"

        case .providerLabel: "AI 서비스"
        case .customNameLabel: "커스텀 이름"
        case .customNamePlaceholder: "예: 회사 Claude Max, 개인 Codex"
        case .shortLabelLabel: "메뉴바 짧은 별칭"
        case .shortLabelPlaceholder: "예: 회사C (비워두면 자동 축약)"
        case .accentColorLabel: "강조 색상"
        case .planOverrideLabel: "플랜"
        case .planAutoDetect: "자동 감지"
        case .authMethodLabel: "인증 방식"
        case .authLocalAuto: "로컬 CLI / 키체인 자동 감지"
        case .authCustomProfile: "별도 프로필 폴더 지정"
        case .authOAuthToken: "OAuth 액세스 토큰 직접 입력"
        case .authSessionCookie: "웹 세션 쿠키 헤더 (Console/Web)"
        case .authAPIKey: "Admin / API 키"
        case .secretInputLabel: "토큰 / 쿠키 / API 키 (Keychain 안전 저장)"
        case .secretSavedHint: "Keychain에 저장됨 (변경할 때만 입력)"
        case .loginInBrowserButton: "브라우저로 로그인 (자동 주입)"
        case .browserLoginTitle: "웹 로그인"
        case .browserLoginHint: "로그인을 완료하면 세션 쿠키를 자동으로 감지해 안전하게 저장합니다. (계정별 독립 세션)"
        case .browserLoginCaptureNow: "현재 세션 바로 가져오기"
        case .browserLoginCapturedBadge: "브라우저 세션이 자동으로 주입되었습니다"
        case .duplicateLocalAutoWarning: "이미 이 서비스의 로컬 자동 감지 계정이 있습니다. 같은 서비스의 다른 계정/플랜을 추가하려면 '웹 세션(브라우저 로그인)', '별도 프로필 폴더', 또는 'API/OAuth 토큰' 방식을 사용하세요."
        case .claudeOrgPickerLabel: "Claude 조직 / 플랜 선택"
        case .claudeOrgAutoFirst: "기본 조직 (자동)"
        case .profilePathLabel: "프로필 디렉토리 경로"
        case .scopeIdentifierLabel: "워크스페이스 / 프로젝트 ID 또는 /u/N 슬롯 (선택)"
        case .budgetUSDLabel: "월 예산 한도 USD (API 플랜 선택사항)"
        case .pinnedToMenuBarLabel: "메뉴바에 바로 노출"
        case .perAccountTemplateLabel: "개별 메뉴바 템플릿"
        case .useGlobalTemplate: "전역 템플릿 따르기"

        case .languageLabel: "표시 언어"
        case .langSystem: "시스템 기본"
        case .langKorean: "한국어"
        case .langEnglish: "English"
        case .metricDisplayLabel: "퍼센트 표시 기준"
        case .refreshIntervalLabel: "자동 새로고침 주기"
        case .launchAtLoginLabel: "로그인 시 자동 실행"
        case .notificationsEnableLabel: "사용량 알림 활성화"
        case .warningThresholdLabel: "주의 알림 임계치"
        case .criticalThresholdLabel: "위험 알림 임계치"
        case .notifyOnResetLabel: "쿼터 리셋 완료 시 알림"
        case .customFormatLabel: "커스텀 포맷 문자열"
        case .customFormatTokensHint: "사용 가능 변수: {name} {short} {provider} {plan} {used} {remaining} {5h} {5h_rem} {wk} {wk_rem} {reset} {cost} {dot}"
        case .livePreviewLabel: "메뉴바 실시간 미리보기"
        case .popoverLivePreviewLabel: "팝오버 대시보드 실시간 미리보기"
        case .previewMyAccounts: "내 계정"
        case .previewSampleData: "샘플 데이터"
        case .showWeeklyInMenuBarLabel: "메뉴바에 주간(%) 함께 표시"
        case .showWeeklyInMenuBarDesc: "커스텀 포맷을 제외한 모든 메뉴바 템플릿에 5시간과 주간 한도를 함께 표시합니다"

        case .checkForUpdates: "지금 업데이트 확인..."
        case .updateReadyRestart: "업데이트 준비됨 · 지금 재시작"
        case .autoCheckUpdatesLabel: "자동으로 업데이트 확인"
        case .autoDownloadUpdatesLabel: "백그라운드 자동 다운로드 및 설치"
        case .updateChannelLabel: "업데이트 채널"
        case .channelStable: "안정판 (Stable)"
        case .channelBeta: "베타 (Beta)"
        case .updaterStatusReady: "Sparkle 자동 업데이트 활성화됨"
        case .updaterStatusUnconfigured: "GitHub Appcast URL 및 EdDSA 공개키 설정 후 자동 업데이트가 활성화됩니다."
        case .currentVersionLabel: "현재 버전"

        case .colorTerracotta: "테라코타"
        case .colorEmerald: "에메랄드"
        case .colorIndigo: "인디고"
        case .colorSky: "스카이"
        case .colorAmber: "앰버"
        case .colorRose: "로즈"
        case .colorViolet: "바이올렛"
        case .colorSlate: "슬레이트"
        }
    }

    private static func en(_ key: L10nKey) -> String {
        switch key {
        case .appTitle: "Cadence"
        case .refreshNow: "Refresh"
        case .settings: "Settings"
        case .quit: "Quit"
        case .addAccount: "Add Account"
        case .editAccount: "Edit Account"
        case .deleteAccount: "Delete"
        case .save: "Save"
        case .cancel: "Cancel"
        case .done: "Done"
        case .scanLocalAccounts: "Scan Local Accounts"
        case .demoMode: "Demo Mode"
        case .demoModeDesc: "Preview all templates with sample Claude, Codex & Gemini multi-accounts"
        case .privacyMode: "Privacy Mode"
        case .privacyModeDesc: "Hide custom account names and emails during screen sharing"
        case .noAccountsTitle: "No accounts configured"
        case .noAccountsSubtitle: "Scan local CLI credentials or add an account to track usage."
        case .lastUpdated: "Updated"
        case .staleBadge: "Cached"
        case .authNeeded: "Auth Required"
        case .loading: "Loading..."

        case .used: "used"
        case .remaining: "left"
        case .resetsIn: "Resets"
        case .resetSoon: "Resetting soon"
        case .paceFast: "High burn"
        case .paceOnTrack: "On track"
        case .paceRelaxed: "Relaxed"
        case .spendLabel: "Spend"
        case .planLabel: "Plan"
        case .primaryWindow: "Session"
        case .weeklyWindow: "Weekly"

        case .displaySettings: "Language and Usage"
        case .behaviorSettings: "App Behavior"
        case .usageThresholds: "Usage Thresholds"
        case .menuBarLayout: "Menu Bar Layout"
        case .dashboardLayout: "Dashboard Layout"
        case .previewDark: "Dark"
        case .previewLight: "Light"
        case .moveUp: "Move Up"
        case .moveDown: "Move Down"
        case .tabGeneral: "General"
        case .tabAccounts: "Accounts"
        case .tabTemplates: "Templates"
        case .tabNotifications: "Notifications"
        case .tabUpdates: "Updates"

        case .tplMiniBar: "Mini Bar"
        case .tplMiniBarDesc: "Icon + name + progress bar (2-tier bars when Weekly is ON)"
        case .tplTextPercent: "Text %"
        case .tplTextPercentDesc: "Icon + name + percentage (5h/weekly when Weekly is ON)"
        case .tplRingGauge: "Ring Gauge"
        case .tplRingGaugeDesc: "Circular gauge (concentric dual-ring when Weekly is ON)"
        case .tplDotMetric: "Status Dot"
        case .tplDotMetricDesc: "Status dot (green/amber/red) + name + percentage"
        case .tplTimerFocus: "Reset Timer"
        case .tplTimerFocusDesc: "Usage percentage alongside reset countdown"
        case .tplCustom: "Custom Format"
        case .tplCustomDesc: "Compose your own format using tokens ({5h}, {wk}, etc.)"

        case .popCompactList: "Compact List"
        case .popCompactListDesc: "High-density horizontal rows for many accounts"
        case .popCardGrid: "Card Grid"
        case .popCardGridDesc: "2-column cards with provider colors and plan badges"
        case .popDetailed: "Detailed Analytics"
        case .popDetailedDesc: "All windows + pace forecast + usage trend sparkline"
        case .popMinimal: "Minimalist"
        case .popMinimalDesc: "Clean core percentages and reset timers only"

        case .modeCombined: "Combined (By Tool)"
        case .modeCombinedDesc: "Group accounts of the same AI tool into 1 item (+N badge) per provider"
        case .modeSplit: "Split (All Accounts)"
        case .modeSplitDesc: "Show every pinned account individually side-by-side in the menu bar"

        case .providerLabel: "AI Provider"
        case .customNameLabel: "Custom Name"
        case .customNamePlaceholder: "e.g. Work Claude Max, Personal Codex"
        case .shortLabelLabel: "Short Menu Bar Alias"
        case .shortLabelPlaceholder: "e.g. W-C (auto-abbreviated if empty)"
        case .accentColorLabel: "Accent Color"
        case .planOverrideLabel: "Plan"
        case .planAutoDetect: "Auto Detect"
        case .authMethodLabel: "Authentication"
        case .authLocalAuto: "Local CLI / Keychain Auto-Detect"
        case .authCustomProfile: "Custom Profile Directory"
        case .authOAuthToken: "Manual OAuth Access Token"
        case .authSessionCookie: "Web Session Cookie Header (Console/Web)"
        case .authAPIKey: "Admin / API Key"
        case .secretInputLabel: "Token / Cookie / API Key (Stored in Keychain)"
        case .secretSavedHint: "Saved in Keychain (enter only to replace)"
        case .loginInBrowserButton: "Sign in with Browser (Auto-Inject)"
        case .browserLoginTitle: "Browser Sign-In"
        case .browserLoginHint: "Sign in below — your session cookie will be detected and injected automatically (isolated per account)."
        case .browserLoginCaptureNow: "Capture Session Now"
        case .browserLoginCapturedBadge: "Browser session captured & injected automatically"
        case .duplicateLocalAutoWarning: "A local auto-detected account already exists for this provider. To add another account or plan for the same service, use Browser Sign-In, a custom profile folder, or an OAuth/API key."
        case .claudeOrgPickerLabel: "Claude Organization / Plan"
        case .claudeOrgAutoFirst: "Default Organization (Auto)"
        case .profilePathLabel: "Profile Directory Path"
        case .scopeIdentifierLabel: "Workspace / Project ID or /u/N Slot (Optional)"
        case .budgetUSDLabel: "Monthly Budget USD (Optional for API)"
        case .pinnedToMenuBarLabel: "Show in Menu Bar"
        case .perAccountTemplateLabel: "Account Menu Bar Template"
        case .useGlobalTemplate: "Use Global Template"

        case .languageLabel: "Language"
        case .langSystem: "System Default"
        case .langKorean: "한국어"
        case .langEnglish: "English"
        case .metricDisplayLabel: "Percentage Mode"
        case .refreshIntervalLabel: "Auto Refresh Interval"
        case .launchAtLoginLabel: "Launch at Login"
        case .notificationsEnableLabel: "Enable Usage Alerts"
        case .warningThresholdLabel: "Warning Threshold"
        case .criticalThresholdLabel: "Critical Threshold"
        case .notifyOnResetLabel: "Notify When Quota Resets"
        case .customFormatLabel: "Custom Format Pattern"
        case .customFormatTokensHint: "Tokens: {name} {short} {provider} {plan} {used} {remaining} {5h} {5h_rem} {wk} {wk_rem} {reset} {cost} {dot}"
        case .livePreviewLabel: "Live Menu Bar Preview"
        case .popoverLivePreviewLabel: "Live Popover Dashboard Preview"
        case .previewMyAccounts: "My Accounts"
        case .previewSampleData: "Sample Data"
        case .showWeeklyInMenuBarLabel: "Show Weekly % in Menu Bar"
        case .showWeeklyInMenuBarDesc: "Applies uniformly to all preset menu bar templates (except Custom Format)"

        case .checkForUpdates: "Check for Updates..."
        case .updateReadyRestart: "Update Ready · Restart Now"
        case .autoCheckUpdatesLabel: "Automatically check for updates"
        case .autoDownloadUpdatesLabel: "Automatically download & install updates"
        case .updateChannelLabel: "Update Channel"
        case .channelStable: "Stable"
        case .channelBeta: "Beta"
        case .updaterStatusReady: "Sparkle auto-update active"
        case .updaterStatusUnconfigured: "Configure GitHub Appcast URL & EdDSA public key to activate auto-updates."
        case .currentVersionLabel: "Current Version"

        case .colorTerracotta: "Terracotta"
        case .colorEmerald: "Emerald"
        case .colorIndigo: "Indigo"
        case .colorSky: "Sky"
        case .colorAmber: "Amber"
        case .colorRose: "Rose"
        case .colorViolet: "Violet"
        case .colorSlate: "Slate"
        }
    }
}
