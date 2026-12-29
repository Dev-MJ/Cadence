# Cadence

macOS 메뉴바에서 **Claude · Codex (OpenAI) · Gemini** 전 플랜의 사용량과 리셋 사이클을 실시간으로 확인하는 네이티브 Swift 6 + SwiftUI 메뉴바 앱입니다.

## 주요 기능
- **3개 에이전트 전 플랜 지원**
  - **Claude**: Free, Pro, Max (5x/20x), Team, Enterprise, API / Console
  - **Codex (OpenAI)**: Free, Plus, Pro, Team, Enterprise, API
  - **Gemini (Google)**: Free, AI Pro, AI Ultra, Workspace, Code Assist (Standard/Enterprise), Gemini API
- **멀티 계정 · 멀티 플랜 · 커스텀 네이밍**
  - 로컬 CLI / Keychain / 다중 프로필(`~/.claude-*`, `~/.codex-*`, `~/.gemini-*`) 및 환경변수 자동 감지
  - 계정별 독립 `WKWebView` 브라우저 로그인 → 세션 쿠키 자동 감지 및 Keychain 주입 (Claude 다중 조직/플랜 자동 선택 포함)
  - 계정별 커스텀 이름, 메뉴바 짧은 별칭, 강조 색상, 플랜 지정, 메뉴바 고정 및 순서 변경
- **3단계 템플릿 시스템**
  - **메뉴바 스타일 (5종 + 커스텀 포맷)**: Mini Bar (주간 ON 시 2단 바), Text %, Ring Gauge (주간 ON 시 2중 동심원 링), Status Dot, Reset Timer, 사용자 커스텀 포맷 (`{dot} {short} {5h}% ({reset})` 등) — **주간(%) 함께 표시** 토글 일괄 적용
  - **메뉴바 노출 모드**: 통합 스트립(Combined) / 계정별 개별 아이템(Split) 전환
  - **팝오버 대시보드 (4종)**: Compact List, Card Grid, Detailed Analytics(Pace 예측 + 스파크라인), Minimalist
- **자동 업데이트 & 재시작 (Sparkle 2)**
  - 백그라운드 자동 확인·다운로드·스테이징 후 원클릭 재시작 설치 (Stable / Beta 채널 지원)
- **한국어 / English** 앱 내 즉시 전환, 프라이버시 모드, 임계치/리셋 알림, 로그인 시 자동 실행

## 빌드 및 실행

```bash
# 단위 테스트
swift test

# Cadence.app 번들 생성 (AppIcon.icns & Sparkle.framework 자동 임베드)
chmod +x scripts/build-app.sh scripts/release.sh
./scripts/build-app.sh

# 앱 실행
open dist/Cadence.app
```

## GitHub 리포지토리 연결 후 Sparkle 자동 업데이트 설정
1. Sparkle의 `generate_keys`로 Ed25519 키 쌍을 생성합니다.
2. GitHub 리포지토리 Secrets에 `SPARKLE_PUBLIC_ED_KEY`, `SPARKLE_PRIVATE_ED_KEY`를 등록합니다.
3. `appcast.xml`을 GitHub Pages(또는 Releases)에 호스팅하고 태그(`git tag v1.0.1 && git push --tags`)를 푸시하면 `.github/workflows/release.yml`이 빌드·서명·배포를 자동 수행합니다.
