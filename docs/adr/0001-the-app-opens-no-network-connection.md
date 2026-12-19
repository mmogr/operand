# ADR 0001: The app opens no network connection and collects nothing

- **Status:** Proposed. Accepted by the change that lands `scripts/check_no_network.sh`.
- **Date:** 2026-12-19
- **Depends on:** nothing
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

The app is free and its source is public. It has no account, no
subscription, no analytics and no advertising, so nothing it does needs a
server. Every feature in [the spec](../spec.md), the language features
included, is specified to run on the device.

A calculator is also used for things people do not expect to leave their
phone: coursework, a budget, a photograph of a page of working.

## Decision

**The app opens no network connection, and stores nothing outside its own
container on the device.**

- No source file under `Sources` or `App` imports `Network`, or names
  `URLSession`, `NWConnection`, `CFNetwork`, `WKWebView` or a socket call.
  `scripts/check_no_network.sh` fails the build on any of them.
- The embedded interpreter is built without its networking modules where
  the build allows, and the bridge imports none of them. The same script
  scans `bridge/`.
- The App Store privacy label is "Data Not Collected", and the privacy
  manifest declares no collected data and no tracking.

## Evidence and its scope

This is a decision about what the app is, not a finding. The evidence is
only that nothing in the spec needs a connection: each feature there names
how it works on the device.

## Kill criterion

The decision is revisited when a feature listed in the spec cannot be built
without failing `scripts/check_no_network.sh`. The reading is that script's
exit status on the change that builds the feature. An exemption is a new
ADR that names the one host, what is sent to it, and why nothing on the
device can do the job.
