<p align="center">
  <img src="Assets/AppIcon.png" alt="Cadence App Icon" width="128" height="128" />
</p>

<h1 align="center">Cadence</h1>

<p align="center">
  macOS 메뉴바에서 <strong>Claude · Codex (OpenAI) · Gemini</strong> 전 플랜의 사용량과 리셋 사이클을 한눈에 확인하는 네이티브 Swift 6 + SwiftUI 메뉴바 앱
</p>

<p align="center">
  <a href="https://github.com/Dev-MJ/Cadence/releases"><img src="https://img.shields.io/github/v/release/Dev-MJ/Cadence?include_prereleases&style=flat-square&color=6173F2" alt="GitHub Release" /></a>
  <a href="https://github.com/Dev-MJ/Cadence/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/Dev-MJ/Cadence/release.yml?style=flat-square&label=release" alt="Release Workflow" /></a>
  <img src="https://img.shields.io/badge/macOS-15.0%2B-111318?style=flat-square&logo=apple" alt="macOS 15+" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/License-MIT-29B882?style=flat-square" alt="License: MIT" />
</p>

---

## Description

**Cadence**는 여러 AI 코딩 도구와 복수의 계정을 동시에 사용하는 개발자를 위한 경량 macOS 메뉴바(`LSUIElement`) 유틸리티입니다. 브라우저 대시보드를 매번 열지 않고도 메뉴바에서 바로 5시간 세션·주간 한도·리셋 카운트다운·소진 속도(Pace)를 확인할 수 있습니다.

### 주요 기능
- **3대 AI 에이전트 전 플랜 지원**
  - **Claude (Anthropic)**: Free, Pro, Max (5x / 20x), Team, Enterprise, API / Console
  - **Codex (OpenAI)**: Free, Plus, Pro, Team, Enterprise, API
  - **Gemini (Google)**: Free, AI Pro, AI Ultra, Workspace, Code Assist (Standard / Enterprise), Gemini API
- **멀티 계정 · 멀티 플랜 · 커스텀 네이밍**
  - 같은 AI 서비스의 여러 계정/플랜(예: `회사 Claude Team` + `개인 Claude Max` + `Claude API`)을 동시에 등록하고 독립적으로 모니터링
  - 계정별 **커스텀 이름**, 메뉴바용 **짧은 별칭**, **강조 색상**, **메뉴바 고정/순서** 커스터마이징
  - 로컬 CLI / Keychain / 다중 프로필(`~/.claude-*`, `~/.codex-*`, `~/.gemini-*`) 자동 감지 + **계정별 독립 `WKWebView` 브라우저 로그인**으로 세션 쿠키 자동 주입 (macOS Keychain 안전 저장)
- **일관된 3단계 템플릿 시스템**
  - **메뉴바 프리셋 (5종 + 커스텀 포맷)** — **주간(%) 함께 표시** 토글을 모든 프리셋에 일관 적용
  - **노출 모드**: **통합 표시(서비스별 묶음)** / **개별 표시(전체 계정 나란히 노출)**
  - **팝오버 대시보드 (4종)**: 컴팩트 리스트, 카드 그리드, 상세 분석(Pace 예측 + 스파크라인), 미니멀 + 설정 내 실시간 미리보기
- **macOS 네이티브 UX**
  - **Sparkle 2** 기반 앱 내 자동 업데이트 확인·다운로드·재시작 설치 (Stable / Beta 채널)
  - 한국어 / English 실시간 전환, 사용률(% Used) / 잔여율(% Remaining) 토글, 임계치·리셋 알림, 화면 공유용 프라이버시 모드, 로그인 시 자동 실행

---

## Visuals

### 메뉴바 템플릿 (주간 표시 OFF / ON)

| 템플릿 | 주간(%) 표시 OFF | 주간(%) 표시 ON |
| :--- | :--- | :--- |
| **미니 바 (Mini Bar)** | 아이콘 + 이름 + 1단 바 + `64%` | 아이콘 + 이름 + 2단 바(5h/주간) + 2단 스택 `64%` / `38%` |
| **텍스트 % (Text %)** | `[C] 회사C 64%` | `[C] 회사C 64%/38%` |
| **링 게이지 (Ring Gauge)** | 단일 링(이니셜) + `64%` | 2중 동심원 링(바깥 5h · 안쪽 주간) + 2단 스택 `64%` / `38%` |
| **상태 도트 (Status Dot)** | `● 회사C 64%` | `● 회사C 64%/38%` |
| **리셋 타이머 (Reset Timer)** | `[C] 회사C 64% · 2h` | `[C] 회사C 64%/38% · 2h` |
| **커스텀 포맷 (Custom)** | `{name}`, `{short}`, `{plan}`, `{5h}`, `{wk}`, `{reset}`, `{cost}`, `{dot}` 등 자유 조합 | *(토큰으로 직접 제어)* |

> **설정 → 템플릿**에서 **메뉴바(Dark/Light)**와 **팝오버 대시보드(내 계정 / 샘플 데이터)**를 모두 실시간으로 미리 보며 선택할 수 있습니다.

---

## Installation

### 요구 사항
- **macOS 15.0 (Sequoia)** 이상 (Apple Silicon / Intel)

### 1. GitHub Releases에서 다운로드 (권장)
1. [Releases 페이지](https://github.com/Dev-MJ/Cadence/releases)에서 최신 `Cadence-x.y.z.zip` 파일을 다운로드합니다.
2. 압축을 풀고 `Cadence.app`을 `/Applications` 폴더로 이동합니다.
3. `Cadence.app`을 실행합니다.
   - *(초기 미공증 빌드 실행 시 macOS 보안 경고가 뜨면 `xattr -dr com.apple.quarantine /Applications/Cadence.app` 실행 또는 시스템 설정 → 개인정보 보호 및 보안에서 허용)*

### 2. 소스에서 직접 빌드
```bash
git clone https://github.com/Dev-MJ/Cadence.git
cd Cadence

# 단위 테스트 실행
swift test

# Cadence.app 번들 생성 (AppIcon.icns & Sparkle.framework 자동 임베드)
chmod +x scripts/build-app.sh scripts/release.sh
./scripts/build-app.sh release

# 앱 실행
open dist/Cadence.app
```

---

## Usage

1. **로컬 계정 자동 연동**: 앱을 처음 실행하거나 **설정 → 계정 → 로컬 계정 자동 감지**를 누르면 로컬에 로그인된 Claude Code, Codex CLI, Gemini CLI 및 다중 프로필을 자동으로 불러옵니다.
2. **멀티 계정 / 브라우저 로그인 추가**:
   - **설정 → 계정 → 계정 추가**에서 AI 서비스를 선택합니다.
   - 커스텀 이름(예: `회사 Claude Team`)과 메뉴바 짧은 별칭(예: `회사C`)을 입력합니다.
   - 인증 방식에서 **웹 세션 쿠키 헤더 → 브라우저로 로그인 (자동 주입)**을 누르면 계정별 독립 브라우저 창이 열리며, 로그인 완료 시 세션이 Keychain에 자동 저장됩니다.
   - Claude 계정에 개인/팀/API 조직이 여러 개 묶여 있으면 조직 선택 드롭다운에서 원하는 플랜을 바로 지정할 수 있습니다.
3. **메뉴바 커스터마이징**:
   - **설정 → 템플릿**에서 통합 표시(서비스별 묶음) / 개별 표시(전체 계정)와 6종 메뉴바 템플릿, 4종 팝오버 대시보드 레이아웃을 실시간 미리보기와 함께 전환합니다.
   - 메뉴바 아이콘을 **우클릭**하면 빠른 새로고침, 표시 모드 전환, 업데이트 확인, 설정 열기를 바로 실행할 수 있습니다.

---

## Support

버그 리포트, 기능 제안, 프로바이더 API 변경 제보는 [GitHub Issues](https://github.com/Dev-MJ/Cadence/issues)에 남겨주세요.

---

## Roadmap

- [x] Claude · Codex · Gemini 전 플랜 사용량 추적 및 로컬 자동 감지
- [x] 계정별 독립 `WKWebView` 브라우저 로그인 & 자동 쿠키 주입
- [x] 5종 메뉴바 프리셋 + 커스텀 포맷 + 4종 팝오버 대시보드 + 실시간 미리보기
- [x] Sparkle 2 자동 업데이트 & GitHub Actions 릴리스 파이프라인
- [ ] Sparkle EdDSA 키 등록 및 Developer ID 공증(Notarization) 자동화
- [ ] macOS Notification Center / 바탕화면 WidgetKit 위젯 지원
- [ ] 선택적 로컬 CLI & JSON 출력 인터페이스

---

## Contributing

PR과 이슈 기여를 환영합니다!

### 프로젝트 구조
```text
Sources/
├── AIBarCore/          # 프로바이더 클라이언트, 모델, 템플릿 포맷터, Keychain/Config 저장소, 알림 평가기
└── AIBar/              # macOS 앱 엔트리, NSStatusItem/CoreGraphics 렌더러, 팝오버/설정 UI, Sparkle 업데이터
Tests/
└── AIBarCoreTests/     # Swift Testing 기반 프로바이더 파서 · 템플릿 · 멀티 계정 · 알림 단위 테스트
Assets/                 # AppIcon.png / AppIcon.icns
scripts/                # build-app.sh, release.sh
```

### 개발 및 검증 명령어
```bash
swift test
./scripts/build-app.sh release
```

---

## Authors and acknowledgment

- **Author**: [Dev-MJ](https://github.com/Dev-MJ)
- **Inspiration & References**:
  - [steipete/CodexBar](https://github.com/steipete/CodexBar) — 로컬 우선 프로바이더 아키텍처 및 듀얼 윈도우 아이디어
  - [robinebers/openusage](https://github.com/robinebers/openusage) — 네이티브 SwiftUI 메뉴바 UX 및 격리된 브라우저 로그인 패턴
  - [sparkle-project/Sparkle](https://github.com/sparkle-project/Sparkle) — macOS 앱 내 자동 업데이트 프레임워크

---

## License

This project is licensed under the **MIT License**.

---

## Project status

활발히 개발 및 개선 중입니다 (`v0.0.x`). GitHub Releases를 통해 최신 버전을 배포하고 있으며, 추후 Sparkle EdDSA 서명이 활성화되면 앱 내에서 자동으로 최신 버전이 설치·재시작됩니다.
