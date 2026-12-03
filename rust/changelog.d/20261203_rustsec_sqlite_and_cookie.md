---
bump: patch
---

### Security

- Require `cookie 0.18.3` (RUSTSEC-2026-0594).
- Consumers that use Chromium or installed-browser profiles can set `default-features = false` to omit the WebDriver dependency on `cookie 0.16.2`. Default builds still include WebDriver for Chrome, Firefox and Safari.
- Require `url 2.5.9` (RUSTSEC-2026-0592).
- Upgrade Command Stream to 1.14.0 to remove the unmaintained Chrono dependency (RUSTSEC-2026-0543).
