---
title: EternalTerminal protocol, reconnection, and trust boundaries
route: /2022/07/03/eternalterminal-docs
kind: post
date: 2022-07-03
updated: 2026-07-10
summary: How EternalTerminal keeps remote shells alive, how its processes reconnect, and what the architecture teaches about local IPC and terminal trust boundaries.
---

In 2022 I wanted to understand how [EternalTerminal](https://github.com/MisterTea/EternalTerminal) could keep a remote shell alive across network changes. I traced the implementation, drew the process and forwarding diagrams, and contributed the resulting [protocol documentation](https://github.com/MisterTea/EternalTerminal/blob/master/docs/protocol.md) in [PR #523](https://github.com/MisterTea/EternalTerminal/pull/523).

The interesting part is not simply that EternalTerminal reconnects. It is where each piece of state lives, which process owns the terminal, and which boundaries carry plaintext.

## The three-process architecture

![EternalTerminal connection overview](connection_overview.png)

EternalTerminal splits a session across three processes:

| Process | Location | Responsibility |
| --- | --- | --- |
| `et` | Client | Starts the session, connects to the server, encrypts network traffic, and presents the local terminal. |
| `etterminal` | Server, as the user | Owns the pseudo-terminal and keeps the shell process alive. |
| `etserver` | Server | Matches clients to terminals, buffers traffic for reconnects, and multiplexes terminal and forwarding packets. |

The split is what makes persistence possible. A dropped laptop connection does not kill `etterminal`, so the shell and its child processes continue running on the server. A new `et` connection can find the existing session and catch up.

## Starting a session

The initial connection has two phases:

1. `et` authenticates with SSH and launches `etterminal` on the destination host.
2. `etterminal` registers a generated client ID and passkey with `etserver` through a local FIFO.
3. `et` opens the EternalTerminal network connection, sends the client ID and protocol version, and receives a status identifying a new or returning client.
4. The client and server exchange an initial payload describing terminal options, tunnels, or jumphost behavior.
5. Terminal input and output begin flowing through `etserver` to the user-owned `etterminal` process.

SSH handles the initial host authentication and process launch. EternalTerminal then takes over the long-lived data path on its own port, which defaults to 2022.

## Reconnecting without losing bytes

A reconnect is a protocol operation, not a fresh login. The client sends the same session identity and receives `RETURNING_CLIENT`. Both directions then exchange a `SequenceHeader` containing the last sequence number each side received.

Each side uses that sequence number to assemble a `CatchupBuffer` of packets the other side missed. The protocol document describes these as encrypted packets. Once the gap is replayed, the connection resumes its normal terminal stream.

This is the core design idea: keep the terminal process alive, assign every buffered packet an order, and make reconnect a deterministic replay from the last acknowledged point.

## Forwarding and jumphosts

Port forwarding shares the same logical connection as terminal updates. A source listener accepts a connection, the other side opens the destination socket, and `PORT_FORWARD_DATA` packets carry bytes between the two file descriptors.

![EternalTerminal port-forwarding architecture](port_forwarding.png)

Forward tunnels listen on the client and connect on the server. Reverse tunnels mirror that flow, including support for forwarding a Unix socket through a temporary server-side path.

Jumphost mode composes the same pieces. EternalTerminal launches one `etterminal` on the jumphost and another on the final destination. The jumphost process proxies protocol packets between its local `etserver` and the destination server.

![EternalTerminal jumphost architecture](jumphost_architecture.png)

## Security lesson 1: local paths are protocol state

[CVE-2022-24951](https://nvd.nist.gov/vuln/detail/CVE-2022-24951), which I think of as EternalTerminal's [crash-and-replace bug](/eternalterminal/crash-and-replace), affected versions before 6.2.0. [Meta's Red Team](https://github.com/metaredteam/external-disclosures/security/advisories/GHSA-546v-59j5-g95q) found and privately reported the vulnerability, and I implemented the EternalTerminal fix before public disclosure. A local attacker could force a service restart, race to replace EternalTerminal's IPC endpoint, and impersonate the router when later clients connected.

My [PR #514](https://github.com/MisterTea/EternalTerminal/pull/514) implemented the connection-path validation and router FIFO relocation for the fix. The durable lesson is that a socket or FIFO path is part of the authentication boundary. Creating a secure object inside an attacker-controlled directory does not make the path secure.

For local IPC, the directory owner, permissions, creation sequence, symlink behavior, and lifetime all matter. Security-sensitive endpoints belong in a user-controlled runtime directory, with every path component checked and created under a deliberate policy.

## Security lesson 2: the broker sees the terminal

The architecture also exposes a separate issue from CVE-2022-24951. The protocol diagram labels terminal buffers between `et` and `etserver` as encrypted, but labels the `etserver` to `etterminal` leg as terminal input and output. The terminal run loop forwards raw terminal bytes through the router FIFO.

That makes `etserver` more than a reconnect router. Under a threat model where the broker process is compromised, it can observe terminal output and inject terminal input for sessions it handles. Any secret typed into the terminal crosses that trust boundary.

This is an architectural observation from the documented data flow, not the CVE above. A stronger design would terminate encryption at the user-owned terminal endpoint and let the broker route authenticated opaque frames plus replay metadata. Reconnection gets harder because keys, sequence state, and endpoint identity must survive independently, but the broker no longer needs plaintext authority over every session.

## What I would carry into a new design

- Keep session identity distinct from a discoverable session locator.
- Treat local IPC directory and endpoint creation as security-critical protocol work.
- Encrypt terminal data end to end, from the interactive client to the terminal-owning process.
- Let reconnect brokers store and replay opaque authenticated frames.
- Put strict size limits and fuzz coverage around every network and local IPC parser.
- Draw process, privilege, and plaintext boundaries early. Architecture diagrams make hidden authority visible.

The complete message flow, packet names, tunnel setup, and run-loop details remain in the [upstream protocol document](https://github.com/MisterTea/EternalTerminal/blob/master/docs/protocol.md). The [6.2.0 release](https://github.com/MisterTea/EternalTerminal/releases/tag/et-v6.2.0) and [NVD record](https://nvd.nist.gov/vuln/detail/CVE-2022-24951) provide the public history for the IPC race fix.
