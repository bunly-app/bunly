import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { randomInt } from "node:crypto";
import { pathToFileURL } from "node:url";
import { createCoach } from "./coach.mjs";
import { localCoach } from "./local-coach.mjs";

function valid(p) {
  const progress = p.v === 2;
  return (
    Object.keys(p).sort().join(",") ===
      (progress
        ? "branch,flashHelp,flashRetry,hintUsed,next,revision,run,scene,v"
        : "branch,hintUsed,next,revision,run,scene,v") &&
    (progress
      ? typeof p.flashHelp === "boolean" &&
        typeof p.flashRetry === "boolean" &&
        (p.flashHelp || p.flashRetry)
      : p.v === 1) &&
    p.scene === "museum.permission.v1" &&
    p.next === "flash" &&
    typeof p.run === "string" &&
    /^[a-f0-9]{32}$/.test(p.run) &&
    typeof p.hintUsed === "boolean" &&
    ((p.branch === "direct_permission" && p.revision === 1) ||
      (p.branch === "repaired_request" && p.revision === 2))
  );
}

export function museumServer({ clock = Date.now, coach = createCoach() } = {}) {
  const tickets = new Map();
  let failures = 0,
    reset = 0;
  return createServer(async (req, res) => {
    const send = (status, body = "", type = "text/plain") => {
      res.writeHead(status, {
        "Content-Type": type === "image/png" ? type : type + "; charset=utf-8",
        "Cache-Control": "no-store",
        "X-Content-Type-Options": "nosniff",
        "Content-Security-Policy":
          "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'",
        "Referrer-Policy": "no-referrer",
      });
      res.end(body);
    };
    try {
      const host = "127.0.0.1:" + req.socket.localPort;
      if (
        req.headers.host !== host ||
        (req.headers.origin && req.headers.origin !== "http://" + host)
      )
        return send(403);
      if (req.method === "GET") {
        if (req.url === "/")
          return send(
            200,
            await readFile(new URL("index.html", import.meta.url)),
            "text/html",
          );
        if (req.url === "/bunly.png")
          return send(
            200,
            await readFile(new URL("../../assets/images/bunly_logo.png", import.meta.url)),
            "image/png",
          );
        if (req.url === "/style.css")
          return send(
            200,
            await readFile(new URL("style.css", import.meta.url)),
            "text/css",
          );
        if (req.url === "/main.js")
          return send(
            200,
            await readFile(new URL("../../build/museum.js", import.meta.url)),
            "text/javascript",
          );
        if (req.url === "/favicon.ico") return send(204);
        return send(404);
      }
      if (
        req.method !== "POST" ||
        !/^application\/json(?:;|$)/.test(req.headers["content-type"] || "")
      )
        return send(400);
      let body = "";
      for await (const chunk of req) {
        body += chunk;
        if (body.length > 512) return send(413);
      }
      const p = JSON.parse(body);
      if (!p || typeof p !== "object") return send(400);
      const now = clock();
      for (const [key, t] of tickets) if (now >= t.expires) tickets.delete(key);
      if (now >= reset) {
        failures = 0;
        reset = now + 60000;
      }
      if (req.url === "/coach") {
        const result = await coach(p);
        return send(200, JSON.stringify(result), "application/json");
      }
      if (req.url === "/confirm") {
        if (req.headers.origin !== "http://" + host) return send(403);
        if (Object.keys(p).length !== 1 || typeof p.claimId !== "string" ||
            !/^[a-f0-9]{32}$/.test(p.claimId)) return send(400);
        for (const t of tickets.values()) {
          if (t.claimId !== p.claimId) continue;
          t.received = true;
          return send(200, "received");
        }
        return send(410);
      }
      if (req.url === "/publish") {
        if (!valid(p)) return send(400);
        for (const [key, t] of tickets) {
          if (t.point.run !== p.run) continue;
          if (t.received || Object.keys(p).some((k) => p[k] !== t.point[k]))
            return send(409);
          return send(200, key);
        }
        if (tickets.size >= 24) return send(429);
        let key;
        do {
          key = String(randomInt(10000000, 100000000));
        } while (tickets.has(key));
        tickets.set(key, { point: p, expires: now + 120000, received: false });
        return send(200, key);
      }
      const claim = req.url === "/claim";
      const retryable = claim && Object.hasOwn(p, "claimId");
      if (
        !["/claim", "/status", "/cancel"].includes(req.url) ||
        Object.keys(p).length !== (retryable ? 2 : 1) ||
        (retryable && (typeof p.claimId !== "string" ||
          !/^[a-f0-9]{32}$/.test(p.claimId))) ||
        typeof p.code !== "string" ||
        !/^\d{8}$/.test(p.code)
      )
        return send(400);
      if (claim && req.headers.origin !== "http://" + host) return send(403);
      if (failures >= 8) return send(429);
      const ticket = tickets.get(p.code);
      if (!ticket) {
        failures++;
        return send(200, "expired");
      }
      if (req.url === "/status")
        return send(200, ticket.received ? "received" : "waiting");
      if (ticket.received || ticket.claimId) {
        // Only the original tab's nonce can replay a lost response. A retry
        // neither creates a second run nor extends the recovery window.
        if (!ticket.received && retryable && ticket.claimId === p.claimId)
          return send(200, JSON.stringify(ticket.point), "application/json");
        return send(409, "used");
      }
      if (req.url === "/cancel") {
        tickets.delete(p.code);
        return send(200, "cancelled");
      }
      if (retryable) {
        if ([...tickets.values()].some((item) => item.claimId === p.claimId))
          return send(409, "used");
        ticket.claimId = p.claimId;
      } else {
        // Older clients did not send a receipt nonce.
        ticket.received = true;
      }
      ticket.expires = now + 120000;
      return send(200, JSON.stringify(ticket.point), "application/json");
    } catch {
      return send(400);
    }
  });
}
if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  const coach = localCoach((event) => console.log(JSON.stringify(event)));
  museumServer({ coach }).listen(38765, "127.0.0.1", () =>
    console.log("Bunly · http://127.0.0.1:38765"),
  );
}
