# Security policy

Report vulnerabilities privately through [GitHub security advisories](https://github.com/qaziabubakar/chatgpt-dictate/security/advisories/new), not in public issues.

## Scope
- The local WebSocket bridge on `127.0.0.1:47321`. It should accept only `chrome-extension://` origins.
- Anything that could let a web page or another app trigger recording or inject pasted text.
- Leaks of transcript history.
