# Security Policy

## Supported versions

The specification is a working draft. Corrections are made on the `main` branch; the current blueprint version (v8.2) is the one maintained.

## Reporting a vulnerability

Report security problems privately through GitHub: open the repository's **Security** tab and choose **Report a vulnerability**. Do not open a public issue or pull request for a problem that implementations could be exposed to.

Examples of security problems in a specification:

* an ambiguity in a canonical encoding or signed input that lets two different values share a signature, or a binding that omits a field it must cover;
* a conformance vector that would make implementations accept an invalid value or reject a valid one;
* schema grants that give a role more than the documented privileges, or append-only rules that can be bypassed;
* a flow (rotation, erasure, retention, wire replay protection) that can be driven into an unsafe state;
* policy data that marks an algorithm as permitted when its source publication does not.

Reports are acknowledged as soon as possible, normally within seven days. Corrections are prepared privately when implementations need time to follow, then published with credit to the reporter unless anonymity is requested.

Factual corrections to policy data that carry no security impact (titles, URLs, dates of advisory publications) may be raised as ordinary issues.

## Related repositories

Vulnerabilities in the Rust implementation are reported to [`pqc-agility/pqc-agility-rust`](https://github.com/pqc-agility/pqc-agility-rust/security).
