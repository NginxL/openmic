# Security policy

Report vulnerabilities privately through [GitHub security advisories](https://github.com/qaziabubakar/chatgpt-dictate/security/advisories/new), not in public issues.

## Scope
- The local WebSocket bridge on `127.0.0.1:47321`. It pins the first extension origin and rejects all others.
- Anything that could let a web page or another app trigger recording or inject pasted text.
- Leaks of transcript history.

## Known limits
- A local process running as your user can forge an `Origin` header. Such a process already has access to your files, so the bridge does not defend against it.
