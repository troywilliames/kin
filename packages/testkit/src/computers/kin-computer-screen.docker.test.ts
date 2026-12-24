import { mkdir, writeFile } from "node:fs/promises";
import type { Server } from "node:http";
import type { AddressInfo } from "node:net";
import path from "node:path";
import { serve } from "@hono/node-server";
import type { ComputerRef } from "@rakazo/adapter-kit";
import { ComputerBrowserProvider, DockerSandboxProvider } from "@rakazo/adapters";
import { describe, expect, it } from "vitest";
import { computerReplayContext } from "./computer-replay.js";
import { EXPORT_FIXTURE_URL, installContactsFixture } from "./computer-replay-fixture.js";

// Kin evidence: one real frame of a Docker computer's screen, with its browser on a local page.
// The kin-screenshots workflow runs this after the computer replay and posts the frame on the PR.
describe.skipIf(!process.env.KIN_COMPUTER_SCREEN_OUT)("Kin computer screen evidence", () => {
  it("captures the computer's screen with its browser open", async () => {
    const out = process.env.KIN_COMPUTER_SCREEN_OUT!;
    if (!process.env.DATA_DIR || !process.env.SANDBOX_SUPERVISOR_TOKEN) {
      throw new Error("Set DATA_DIR and SANDBOX_SUPERVISOR_TOKEN as the computer replay does");
    }
    const { supervisorApp } = await import("@rakazo/sandbox-supervisor");
    const server = serve({ fetch: supervisorApp.fetch, hostname: "127.0.0.1", port: 0 }) as Server;
    if (!server.listening) await new Promise((resolve) => server.once("listening", resolve));
    const sandbox = new DockerSandboxProvider(
      `http://127.0.0.1:${(server.address() as AddressInfo).port}`,
      process.env.SANDBOX_SUPERVISOR_TOKEN,
    );
    const context = {
      ...computerReplayContext(),
      botId: `kin-screen-${Date.now()}`,
      signal: AbortSignal.timeout(240_000),
    };
    const homePath = path.join(process.env.DATA_DIR, "homes", context.botId);
    await mkdir(homePath, { recursive: true });
    let computer: ComputerRef | undefined;
    try {
      computer = await sandbox.provision({ botId: context.botId, homePath }, context);
      await sandbox.prepare(computer, context);
      await installContactsFixture(sandbox, computer, context);
      const page = await new ComputerBrowserProvider({ sandbox }).navigate(
        computer,
        { url: EXPORT_FIXTURE_URL },
        context,
      );
      expect(page.title).toBe("Contacts");
      const frame = await sandbox.observe(computer, context);
      expect(frame.mimeType).toBe("image/png");
      await mkdir(out, { recursive: true });
      await writeFile(path.join(out, "computer-screen.png"), frame.image);
      await writeFile(
        path.join(out, "computer-screen.json"),
        `${JSON.stringify(
          {
            capturedAt: frame.capturedAt,
            width: frame.width,
            height: frame.height,
            activeWindow: frame.activeWindow?.title,
            pageTitle: page.title,
            pageUrl: page.url,
          },
          null,
          2,
        )}\n`,
      );
    } finally {
      try {
        if (computer)
          await sandbox.destroy(computer, { ...context, signal: AbortSignal.timeout(30_000) });
      } finally {
        server.closeAllConnections();
        await new Promise((resolve) => server.close(resolve));
      }
    }
  }, 300_000);
});
