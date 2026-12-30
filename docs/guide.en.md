# Account and display guide

[README](../README.en.md) · [한국어](guide.md)

## Connect accounts

Right-click the Cadence menu bar icon and open **Settings → Accounts**.

- Choose **Scan Local Accounts** to find accounts signed in to Claude Code, Codex CLI, and Gemini CLI on this Mac, including separate profiles.
- To track work and personal accounts for the same service, choose **Add Account**. Select the service and authentication method, then give each account a distinct name and short alias.

To connect through a browser, select **Web Session Cookie Header** and click **Sign in with Browser**. Each account opens in a separate window. After signing in, check the account details and click **Save**. Cadence stores session cookies in macOS Keychain.

## Choose which accounts appear

Enable **Show in Menu Bar** for each account you want to pin. In **Settings → Templates**, choose a display mode.

- **Combined (By Tool)** shows one account per service. The `+N` badge counts the other accounts.
- **Split (All Accounts)** shows pinned accounts side by side so you can compare accounts for the same service.

## Show usage and reset times

Choose Mini Bar, Text %, Ring Gauge, Status Dot, or Reset Timer. Turn on **Show Weekly % in Menu Bar** to see both five-hour and weekly limits.

With Custom Format, you choose each field directly. For example, `{short} {5h}/{wk} · {reset}` shows the alias, five-hour usage, weekly usage, and time until reset. Use `{5h_rem}` and `{wk_rem}` for remaining percentages.

In **Settings → Templates**, you can also preview the dashboard that opens when you click the menu bar icon. Choose the detailed view to see how quickly you’re using your quota.
