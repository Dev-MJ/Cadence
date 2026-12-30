# 빌드 및 기여

[README](README.md) · [English](CONTRIBUTING.en.md)

## 소스에서 빌드하기

macOS 15 이상에서 Swift 6과 macOS SDK가 포함된 Xcode를 사용하세요.

```sh
git clone https://github.com/Dev-MJ/Cadence.git
cd Cadence
swift test
./scripts/build-app.sh release
open dist/Cadence.app
```

## 코드 구조

- [AIBar](Sources/AIBar)에서 메뉴 막대, 대시보드, 설정 화면과 Sparkle 업데이트를 관리합니다.
- [AIBarCore](Sources/AIBarCore)에서 서비스별 사용량 조회, 키체인 저장, 템플릿 처리와 알림 조건을 관리합니다.
- [AIBarCoreTests](Tests/AIBarCoreTests)에 사용량 파싱, 계정, 템플릿과 알림 테스트가 있습니다.

버그나 기능 제안은 [GitHub Issues](https://github.com/Dev-MJ/Cadence/issues)에 남겨 주세요. PR에는 변경 내용과 테스트 결과를 적어 주세요.

## 개발자 및 참고 프로젝트

[Dev-MJ](https://github.com/Dev-MJ) · [CodexBar](https://github.com/steipete/CodexBar) · [openusage](https://github.com/robinebers/openusage) · [Sparkle](https://github.com/sparkle-project/Sparkle)
