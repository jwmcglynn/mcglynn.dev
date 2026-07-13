---
title: EternalTerminal's crash-and-replace bug
route: /eternalterminal/crash-and-replace
kind: page
updated: 2026-07-10
summary: A historical note on CVE-2022-24951 and the plaintext router architecture that gave ET's broker read and write access to every attached terminal.
---

> **Historical status.** CVE-2022-24951 affected EternalTerminal before version 6.2.0 and was fixed in 6.2.0. This page documents the old vulnerability and a separate architectural weakness in the design I analyzed at the time. It is not a claim that current releases remain vulnerable to the CVE.

I think of CVE-2022-24951 as the **crash-and-replace bug**. A local attacker could force the EternalTerminal router through a restart, race to replace its predictable IPC endpoint, and impersonate the router when future clients connected.

The CVE was a filesystem race. Its impact also exposed a more fundamental problem: the router was trusted with plaintext terminal traffic.

The vulnerability was found and privately reported by [Meta's Red Team](https://github.com/metaredteam/external-disclosures/security/advisories/GHSA-546v-59j5-g95q). I implemented the fix in EternalTerminal before the vulnerability was publicly disclosed. To understand the security boundary well enough to fix it, I traced session startup, reconnection, forwarding, and jumphost behavior, then wrote the [EternalTerminal protocol documentation](https://github.com/MisterTea/EternalTerminal/blob/master/docs/protocol.md) and upstreamed it in [PR #523](https://github.com/MisterTea/EternalTerminal/pull/523). That work made the router's plaintext authority visible.

## The crash-and-replace sequence

The vulnerable router endpoint, `etserver.idpasskey.fifo`, lived under the world-writable `/tmp` directory. During startup, `etserver` removed the old endpoint and then bound a new one. A local attacker who could crash or restart the service could race into that gap and take control of the expected path.

Once the attacker owned the path, the real service failed to start and a fake router could stand in its place. Future clients treated that endpoint as the source of truth. The published proof of concept demonstrated command injection into a client session.

That is the crash-and-replace shape:

1. Crash or restart the router.
2. Win the race for its predictable IPC path.
3. Replace the router with an attacker-controlled process.
4. Wait for future terminal sessions to attach.

![Historical CVE-2022-24951 crash-and-replace sequence](et-crash-and-replace.svg)

My fix shipped in EternalTerminal 6.2.0 before public disclosure. [PR #514](https://github.com/MisterTea/EternalTerminal/pull/514) contains the connection-path validation and router FIFO relocation I implemented for this issue.

## The larger architectural flaw

The network connection was not simply unencrypted. EternalTerminal encrypted terminal packets between the `et` client and `etserver`, but that encryption terminated at the router. The local connection from `etserver` to each user-owned `etterminal` carried raw terminal input and output.

That made `etserver` a plaintext authority, not an opaque reconnect broker. It could:

- read every byte of terminal output;
- inject arbitrary terminal input;
- capture secrets typed into a terminal; and
- exercise that read/write authority over every terminal session registered with that router.

In practical terms, control of the router meant control of every attached term's I/O stream. The router did not automatically gain every user's operating-system privileges, but it could act through their active shells by observing output and injecting keystrokes.

![EternalTerminal router with encrypted client traffic and plaintext links to every attached terminal](et-plaintext-router.svg)

## The CVE and the architecture are different

CVE-2022-24951 let a local attacker **become** the router by replacing its IPC endpoint. Version 6.2.0 fixed that historical path-hijacking bug.

The architectural issue is the amount of authority held by the legitimate router. Fixing who can claim the IPC path does not change what the process at that path can see and do. A compromised `etserver` still sits at the plaintext trust boundary for the sessions it handles.

Keeping these separate matters. One is a fixed implementation vulnerability. The other is a design lesson about where encryption terminates and which process is allowed to see terminal data.

## A stronger boundary

A stronger design would terminate terminal encryption in the user-owned `etterminal` process. The router would store, forward, and replay opaque authenticated frames without holding terminal keys or seeing plaintext.

That makes reconnection more involved: endpoint identity, sequence state, replay windows, and key continuity must survive network loss. But it removes the broker's need for full read/write access to every terminal stream.

![Stronger EternalTerminal boundary with endpoint encryption and an opaque reconnect broker](et-end-to-end-boundary.svg)

## Sources

- [CVE-2022-24951 in NVD](https://nvd.nist.gov/vuln/detail/CVE-2022-24951)
- [GitHub security advisory and proof of concept](https://github.com/metaredteam/external-disclosures/security/advisories/GHSA-546v-59j5-g95q)
- [EternalTerminal 6.2.0 release](https://github.com/MisterTea/EternalTerminal/releases/tag/et-v6.2.0)
- [Historical EternalTerminal protocol flow](https://github.com/MisterTea/EternalTerminal/blob/113fb23133eabce3d11681392d75ba4772814b44/docs/protocol.md)
- [Protocol documentation contribution, PR #523](https://github.com/MisterTea/EternalTerminal/pull/523)
- [My full EternalTerminal protocol walkthrough](/2022/07/03/eternalterminal-docs)
