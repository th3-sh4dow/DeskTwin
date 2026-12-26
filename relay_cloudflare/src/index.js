/**
 * BickySync Zero-Knowledge Blind Relay — Cloudflare Worker + Durable Object
 *
 * Security & privacy guarantees:
 *   - All app payloads are end-to-end encrypted with AES-256-GCM INSIDE the client
 *     before entering the WebSocket. This worker ONLY forwards opaque binary bytes.
 *   - Zero accounts, zero database rows, zero file storage, zero observability logs.
 *   - Works on strict campus/hostel Wi-Fi (outbound WSS port 443 looks like HTTPS)
 *     and across 4G/5G anywhere in the world.
 *   - Uses Durable Object WebSocket Hibernation API so idle links cost near-zero.
 */

const ROOM_RE = /^[a-f0-9]{16,128}$/i;
const ID_RE = /^[a-zA-Z0-9_-]{4,64}$/;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (url.pathname === "/" || url.pathname === "/health") {
      return new Response(
        JSON.stringify({
          ok: true,
          service: "bickysync-blind-relay",
          zeroKnowledge: true,
        }),
        {
          headers: {
            "content-type": "application/json",
            "cache-control": "no-store",
          },
        }
      );
    }

    // Route: /ws/<roomId>?ch=control|bulk&sid=<deviceSlot>&tid=<transferId>
    const match = url.pathname.match(/^\/ws\/([a-f0-9]+)$/i);
    if (!match) {
      return new Response("Not found", { status: 404 });
    }

    const roomId = match[1].toLowerCase();
    if (!ROOM_RE.test(roomId)) {
      return new Response("Invalid room id", { status: 400 });
    }

    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response("Expected WebSocket upgrade", { status: 426 });
    }

    const ch = url.searchParams.get("ch") || "control";
    const sid = url.searchParams.get("sid") || "";
    const tid = url.searchParams.get("tid") || "";

    if ((ch !== "control" && ch !== "bulk") || !ID_RE.test(sid)) {
      return new Response("Invalid channel or session id", { status: 400 });
    }
    if (ch === "bulk" && !ID_RE.test(tid)) {
      return new Response("Invalid transfer id", { status: 400 });
    }

    const stub = env.RELAY_ROOM.get(env.RELAY_ROOM.idFromName(roomId));
    return stub.fetch(request);
  },
};

export class RelayRoom {
  constructor(state) {
    this.state = state;
  }

  async fetch(request) {
    const url = new URL(request.url);
    const ch = url.searchParams.get("ch") || "control";
    const sid = url.searchParams.get("sid") || "";
    const tid = url.searchParams.get("tid") || "";

    const pair = new WebSocketPair();
    const client = pair[0];
    const server = pair[1];

    const slotKey = ch === "control" ? `c:${sid}` : `b:${tid}:${sid}`;
    const peers = this.state.getWebSockets();

    // Replace any stale socket holding the exact same slot (do NOT emit peer_left!).
    for (const ws of peers) {
      const att = ws.deserializeAttachment();
      if (att && att.slotKey === slotKey) {
        try {
          ws.serializeAttachment({ ...att, replaced: true });
          ws.close(1000, "replaced");
        } catch (_) {}
      }
    }

    // Enforce max 2 peers per control room or per bulk transfer id.
    const sameGroup = this.state.getWebSockets().filter((ws) => {
      const att = ws.deserializeAttachment();
      if (!att) return false;
      if (ch === "control") return att.ch === "control" && att.sid !== sid;
      return att.ch === "bulk" && att.tid === tid && att.sid !== sid;
    });

    if (sameGroup.length >= 2) {
      return new Response("Room busy", { status: 409 });
    }

    server.serializeAttachment({ ch, sid, tid, slotKey });
    this.state.acceptWebSocket(server);

    // Notify both sides via lightweight TEXT control frame when paired peer is present.
    // All encrypted user payloads travel strictly as BINARY frames.
    if (sameGroup.length === 1) {
      try {
        server.send("peer_ready");
        sameGroup[0].send("peer_ready");
      } catch (_) {}
    }

    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws, message) {
    const sender = ws.deserializeAttachment();
    if (!sender) return;

    // Text "ping" handled at edge without waking the other peer unnecessarily.
    if (typeof message === "string") {
      if (message === "ping") {
        try {
          ws.send("pong");
        } catch (_) {}
      }
      return;
    }

    // Binary frames are opaque AES-256-GCM ciphertext: pipe verbatim to matching peer.
    for (const other of this.state.getWebSockets()) {
      if (other === ws) continue;
      const target = other.deserializeAttachment();
      if (!target) continue;

      if (sender.ch === "control" && target.ch === "control") {
        try {
          other.send(message);
        } catch (_) {}
      } else if (
        sender.ch === "bulk" &&
        target.ch === "bulk" &&
        sender.tid === target.tid
      ) {
        try {
          other.send(message);
        } catch (_) {}
      }
    }
  }

  webSocketClose(ws) {
    const closing = ws.deserializeAttachment();
    if (!closing || closing.replaced) return;
    // Only notify peer_left if NO newer replacement socket holds this slot.
    const hasReplacement = this.state.getWebSockets().some((other) => {
      if (other === ws) return false;
      const att = other.deserializeAttachment();
      return att && att.slotKey === closing.slotKey;
    });
    if (hasReplacement) return;
    for (const other of this.state.getWebSockets()) {
      if (other === ws) continue;
      const target = other.deserializeAttachment();
      if (!target) continue;
      if (closing.ch === "control" && target.ch === "control") {
        try {
          other.send("peer_left");
        } catch (_) {}
      }
    }
  }

  webSocketError(ws) {
    try {
      ws.close(1011, "error");
    } catch (_) {}
  }
}
