# Build and contribute

[README](README.en.md) · [한국어](CONTRIBUTING.md)

## Build from source

Use macOS 15 or later and a version of Xcode that includes Swift 6 and the macOS SDK.

```sh
git clone https://github.com/Dev-MJ/Cadence.git
cd Cadence
swift test
./scripts/build-app.sh release
open dist/Cadence.app
```

## Code layout

- [AIBar](Sources/AIBar) manages the menu bar, dashboard, settings, and Sparkle updates.
- [AIBarCore](Sources/AIBarCore) handles usage queries, Keychain storage, template formatting, and alert rules.
- [AIBarCoreTests](Tests/AIBarCoreTests) covers usage parsing, accounts, templates, and alerts.

Report bugs and suggest features in [GitHub Issues](https://github.com/Dev-MJ/Cadence/issues). In pull requests, describe the changes and include your test results.

## Author and acknowledgments

[Dev-MJ](https://github.com/Dev-MJ) · [CodexBar](https://github.com/steipete/CodexBar) · [openusage](https://github.com/robinebers/openusage) · [Sparkle](https://github.com/sparkle-project/Sparkle)
