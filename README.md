# Folio Connect

Local MCP integration for Folio 0.2+ on macOS 26+. The same stdio server powers a ChatGPT Desktop plugin and a Gemini CLI extension. The binary supports Apple Silicon and Intel. This repository contains the connector only. Folio itself is distributed separately.

## Choose what to share

Open Folio → Settings → Folio Connect. Turn on sharing and select individual pages. Agenda summaries and accepting proposed drafts each have their own switch. Return to the same panel to review incoming drafts. Changes to existing pages are never applied by this connector.

## Gemini CLI

Run `gemini extensions install https://github.com/opbnq-q/folio-connect` and review the requested local tool configuration. Restart the CLI and use /mcp to inspect the available tools. This package targets Gemini CLI. It does not install into the consumer Gemini website.

## ChatGPT Desktop

Clone this repository and open it as a trusted project with local execution enabled. Its local marketplace is in `.agents/plugins/marketplace.json`. Restart the desktop client and look for Folio in the plugin directory's local sources. Install Folio Connect if local plugins are available for your account. The portable plugin directory is `plugins/folio-connect`. For clients that support ZIP import, package the contents of that directory with plugin.json and mcp.json at the archive root. Public directory publication is separate from this GitHub release.

## MCP clients

Use the absolute path to `plugins/folio-connect/bin/folio-mcp` as your stdio server command. The server accepts newline-delimited JSON-RPC over standard input. It has no network listener. Available tools are `folio_search`, `folio_read`, `folio_agenda` and `folio_propose_note`.

## Data and permissions

The connector reads the plain-text snapshot written by Folio at `~/Library/Application Support/Folio/Connect/Shared.json` and queues proposals under `Connect/Inbox`. It does not scan the complete notes database. The host AI provider may receive any returned data. Only enable trusted clients. Disabling sharing removes the snapshot from disk. Copies already received by clients are beyond the connector's control. If Folio is closed, the last snapshot remains until sharing is turned off.

## Verification

The local executable is ad-hoc signed. If macOS policy blocks the downloaded binary, review Server.swift, rebuild locally with Xcode using `./build.sh` and test with `python3 test.py`. The test uses a temporary home directory. No keys, cloud account or network access are required for the server.
