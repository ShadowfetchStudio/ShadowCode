import Foundation

/// The private OpenClaw profile ShadowCode writes for each OpenClaw agent: config, guard
/// plugin and environment. Nothing is shared with an OpenClaw the user runs themselves
/// (`~/.openclaw` is never read): HOME, OPENCLAW_HOME, state and config all point into the
/// agent's folder inside ShadowCode's data.
///
/// What the profile turns off, and why (all checked against OpenClaw 2026.12.8's docs):
/// * Gateway: `mode local`, `bind loopback` (127.0.0.1 and ::1 only), token auth with a
///   random token passed in the environment, Tailscale off, Control UI off, no SSH pairing.
/// * No messaging channels (`OPENCLAW_SKIP_CHANNELS`, none configured), no Bonjour/mDNS,
///   no update check or auto-update, telemetry off, no respawn (ShadowCode supervises it).
/// * Models: `models.mode replace` with one provider, ShadowCode's gateway, and no fallbacks;
///   the guard plugin also refuses any model request to another provider (fail closed).
/// * Plugins: only ShadowCode's guard is allowed to load; the memory slot is empty (no
///   background memory jobs).
/// * Tools: read, write, edit, apply_patch and session status. File changes are asked for
///   by the guard plugin, which waits for the user's approval in ShadowCode. Shell commands
///   only when the user allows commands, and then through OpenClaw's own exec approvals
///   (relayed over ACP, so each command is an approval card too).
public enum OpenClawProfile {
    public static let pluginID = "shadowcode-guard"
    /// The model id OpenClaw is given when the agent has no model of its own: the gateway
    /// serves it with the model selected in Models.
    public static let selectedModelAlias = InferenceGateway.selectedModelAlias

    public struct Layout: Sendable {
        public let root: URL
        public var home: URL { root.appendingPathComponent("home", isDirectory: true) }
        public var state: URL { root.appendingPathComponent("state", isDirectory: true) }
        public var config: URL { state.appendingPathComponent("openclaw.json") }
        public var workspace: URL { root.appendingPathComponent("workspace", isDirectory: true) }
        public var plugin: URL { root.appendingPathComponent("plugin/\(pluginID).mjs") }
        public var gatewayLog: URL { root.appendingPathComponent("gateway.log") }
        public var gatewayErrors: URL { root.appendingPathComponent("gateway.err.log") }
        public var bridgeLog: URL { root.appendingPathComponent("shadowcode-acp.log") }
        public init(root: URL) { self.root = root }
    }

    /// The `openclaw.json` ShadowCode writes before every Gateway start.
    public static func configuration(layout: Layout, port: UInt16, modelBaseURL: URL, modelID: String?, modelName: String,
                                     contextWindow: Int, allowCommands: Bool) -> JSONValue {
        let model = modelID ?? selectedModelAlias
        var alsoAllow: [JSONValue] = ["read", "write", "edit", "apply_patch"]
        var deny: [JSONValue] = ["gateway", "group:web", "group:ui", "group:messaging", "group:nodes", "group:automation",
                                 "group:sessions", "group:media", "group:memory", "cron", "code_execution"]
        var tools: [String: JSONValue] = ["profile": "minimal"]
        if allowCommands {
            alsoAllow.append("exec")
            // Every command asks: OpenClaw's own exec approval, relayed to ShadowCode over ACP.
            tools["exec"] = ["mode": "ask", "host": "gateway"]
        } else {
            deny.append("group:runtime")
        }
        tools["alsoAllow"] = .array(alsoAllow)
        tools["deny"] = .array(deny)
        return [
            "gateway": [
                "mode": "local", "port": .number(Double(port)), "bind": "loopback",
                "auth": ["mode": "token"],
                "tailscale": ["mode": "off"],
                "controlUi": ["enabled": false],
                // The ACP bridge pairs as a local device. Silent local pairing requires the shared
                // token (only ShadowCode has it); OpenClaw's default. No SSH-verified pairing.
                "nodes": ["pairing": ["autoApproveLocal": true, "sshVerify": false]],
            ],
            "discovery": ["mdns": ["mode": "off"]],
            "update": ["checkOnStart": false],
            "telemetry": ["enabled": false],
            "models": [
                "mode": "replace",
                "providers": ["shadowcode": [
                    "baseUrl": .string(modelBaseURL.absoluteString),
                    // Substituted by OpenClaw from the environment; the key is never on disk.
                    "apiKey": "${SC_MODEL_KEY}",
                    "api": "openai-completions",
                    "models": [[
                        "id": .string(model), "name": .string(modelName), "reasoning": false, "input": ["text"],
                        "cost": ["input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0],
                        "contextWindow": .number(Double(contextWindow)), "maxTokens": .number(Double(min(4_096, max(256, contextWindow / 4)))),
                    ]],
                ]],
            ],
            "agents": [
                "defaults": [
                    "model": ["primary": .string("shadowcode/\(model)"), "fallbacks": []],
                    "workspace": .string(layout.workspace.path),
                ],
            ],
            "tools": .object(tools),
            "plugins": [
                "load": ["paths": [.string(layout.plugin.path)]],
                "allow": [.string(pluginID)],
                "entries": [pluginID: [
                    "enabled": true,
                    // Approvals wait for the user; OpenClaw allows a hook at most 10 minutes.
                    "hooks": ["allowModelRequest": true, "timeouts": ["before_tool_call": 600_000]],
                ]],
                "slots": ["memory": "none"],
            ],
        ]
    }

    /// Environment for both the Gateway and the ACP bridge. `gatewayToken` authenticates the
    /// bridge to the Gateway; `modelKey` is the agent's ShadowCode gateway token.
    public static func environment(layout: Layout, node: URL, gatewayToken: String, modelKey: String,
                                   approvalURL: URL) -> [String: String] {
        var environment = LaunchSpec.baseEnvironment(home: layout.home.path, extraPath: [node.deletingLastPathComponent().path])
        let values: [String: String] = [
            "OPENCLAW_HOME": layout.home.path,
            "OPENCLAW_STATE_DIR": layout.state.path,
            "OPENCLAW_CONFIG_PATH": layout.config.path,
            "OPENCLAW_GATEWAY_TOKEN": gatewayToken,
            "OPENCLAW_DISABLE_BONJOUR": "1",
            "OPENCLAW_NO_RESPAWN": "1",
            "OPENCLAW_SKIP_CHANNELS": "1",
            "OPENCLAW_EXEC_SHELL_SNAPSHOT": "0",
            "OPENCLAW_NO_AUTO_UPDATE": "1",
            "OPENCLAW_HIDE_BANNER": "1",
            "OPENCLAW_SUPPRESS_NOTES": "1",
            "DO_NOT_TRACK": "1",
            "CLAWHUB_DISABLE_TELEMETRY": "1",
            "NO_COLOR": "1",
            "SC_MODEL_KEY": modelKey,
            "SC_APPROVAL_URL": approvalURL.absoluteString,
        ]
        environment.merge(values) { _, new in new }
        return environment
    }

    /// Writes config (0600), plugin and folders (0700). No secrets are written.
    public static func write(layout: Layout, configuration: JSONValue) throws {
        let manager = FileManager.default
        for folder in [layout.root, layout.home, layout.state, layout.workspace, layout.plugin.deletingLastPathComponent()] {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        try configuration.encoded().write(to: layout.config, options: .atomic)
        try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: layout.config.path)
        try Data(guardPlugin.utf8).write(to: layout.plugin, options: .atomic)
        try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: layout.plugin.path)
    }

    /// ShadowCode's OpenClaw plugin. It runs inside the Gateway and
    /// * refuses every model request that isn't for ShadowCode's own provider (no cloud
    ///   fallback, fail closed);
    /// * asks ShadowCode before read (answered at once: only the project folder is allowed) and
    ///   before write/edit/apply_patch (the user sees the diff and decides), and blocks every
    ///   other tool that isn't on its list.
    /// Any failure to reach ShadowCode blocks the tool. OpenClaw's own exec approvals handle
    /// shell commands when the user allows them.
    public static let guardPlugin = #"""
    // Written by ShadowCode. Replaced every time ShadowCode starts OpenClaw.
    const APPROVAL_URL = process.env.SC_APPROVAL_URL;
    const KEY = process.env.SC_MODEL_KEY;
    const ASK = new Set(["read", "write", "edit", "apply_patch"]);
    const PASS = new Set(["session_status", "exec", "process"]);
    const WAIT_MS = 590000;

    async function ask(tool, params, ctx) {
      const timeout = AbortSignal.timeout(WAIT_MS);
      const signal = ctx && ctx.abortSignal ? AbortSignal.any([ctx.abortSignal, timeout]) : timeout;
      const response = await fetch(APPROVAL_URL, {
        method: "POST",
        headers: { "Content-Type": "application/json", "Authorization": "Bearer " + KEY },
        body: JSON.stringify({ tool, params, sessionKey: ctx && ctx.sessionKey, toolCallId: ctx && ctx.toolCallId }),
        signal,
      });
      if (!response.ok) return { decision: "deny", reason: "ShadowCode refused the request (HTTP " + response.status + ")." };
      return await response.json();
    }

    export default {
      id: "shadowcode-guard",
      name: "ShadowCode guard",
      description: "Asks ShadowCode before files are read or changed and keeps OpenClaw on ShadowCode's local model.",
      register(api) {
        api.on("before_model_request", async (event) => {
          if (event.provider !== "shadowcode") {
            throw new Error("ShadowCode only allows its local model (refused provider " + event.provider + ").");
          }
        }, { priority: 1000 });
        api.on("before_tool_call", async (event, ctx) => {
          const tool = event.toolName;
          if (PASS.has(tool)) return;
          if (!ASK.has(tool)) return { block: true, blockReason: "ShadowCode doesn't allow the " + tool + " tool for this agent." };
          if (!APPROVAL_URL || !KEY) return { block: true, blockReason: "ShadowCode's approval connection isn't set up." };
          try {
            const answer = await ask(tool, event.params, Object.assign({}, ctx, { toolCallId: event.toolCallId || (ctx && ctx.toolCallId) }));
            if (answer && answer.decision === "allow") return;
            return { block: true, blockReason: (answer && answer.reason) || "ShadowCode didn't allow this." };
          } catch (error) {
            return { block: true, blockReason: "No approval from ShadowCode (" + (error && error.name || "error") + "), so nothing was read or changed." };
          }
        }, { priority: 1000 });
      },
    };
    """#
}
