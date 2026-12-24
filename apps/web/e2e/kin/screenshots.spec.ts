import { mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import type { Page } from "@playwright/test";
import { expect, test } from "@playwright/test";
import { completeOnboarding, openBotPanel, openUserSettings, signup } from "../helpers/helpers";

// Kin PR evidence: the same screens at a desktop and a phone viewport, run by
// scripts/kin/screenshots.ts. Every screen must render except the known gaps below, which are
// recorded as skipped with the reason. Any other skip fails the test.
const out = process.env.KIN_SCREENSHOT_DIR;
const SCREENS = ["sign-up", "chat", "bot-panel", "computer", "settings", "settings-computer"];
// The menu path to these differs from the helper's; tracked as a follow-up to #5.
const knownGaps: Record<string, string[]> = {
  desktop: ["settings-computer"],
  phone: ["settings", "settings-computer"],
};

const viewports = [
  { name: "desktop", use: { viewport: { width: 1440, height: 900 } } },
  {
    name: "phone",
    use: {
      viewport: { width: 390, height: 844 },
      deviceScaleFactor: 2,
      isMobile: true,
      hasTouch: true,
    },
  },
] as const;

for (const { name: viewport, use } of viewports) {
  test.describe(viewport, () => {
    test.use(use);

    test(`captures the main screens on ${viewport}`, async ({ page }) => {
      test.skip(!out, "Run through scripts/kin/screenshots.ts");
      test.setTimeout(240_000);
      const dir = out!;
      await mkdir(dir, { recursive: true });
      const captured: string[] = [];
      const skipped: { screen: string; reason: string }[] = [];
      const shoot = async (screen: string) => {
        await page.screenshot({
          path: path.join(dir, `${viewport}-${screen}.png`),
          animations: "disabled",
          caret: "hide",
        });
        captured.push(screen);
      };
      // A screen a viewport does not offer gives up after 15 seconds instead of the test's time.
      const optional = async (screen: string, open: (page: Page) => Promise<void>) => {
        page.setDefaultTimeout(15_000);
        try {
          await open(page);
          await shoot(screen);
        } catch (error) {
          skipped.push({ screen, reason: String(error).split("\n")[0]!.slice(0, 200) });
          await page.keyboard.press("Escape").catch(() => undefined);
        } finally {
          // playwright.config.ts sets no actionTimeout, so 0 (bounded by the test timeout) is the
          // value this restores.
          page.setDefaultTimeout(0);
        }
      };

      await page.goto("/sign-up");
      await expect(page.getByRole("heading", { name: "Create your account" })).toBeVisible();
      await shoot("sign-up");

      await signup(
        page,
        `evidence-${viewport}-${Date.now()}@example.test`,
        "password12",
        "Hartwell Supervisor",
      );
      await completeOnboarding(page);
      await shoot("chat");

      await optional("bot-panel", openBotPanel);
      await optional("computer", async () => {
        const preview = page.getByTestId("computer-preview");
        await expect(preview).toBeVisible({ timeout: 10_000 });
        await preview.hover();
        await preview.getByTestId("computer-preview-open").click({ timeout: 10_000 });
        await expect(page.getByRole("button", { name: "Close computer" })).toBeVisible({
          timeout: 10_000,
        });
      });
      await page.goto("/app");
      await optional("settings", async () => {
        await openUserSettings(page);
      });
      await optional("settings-computer", async () => {
        await openUserSettings(page, "computer");
      });

      await writeFile(
        path.join(dir, `${viewport}.json`),
        `${JSON.stringify({ viewport, expected: SCREENS.length, captured, skipped }, null, 2)}\n`,
      );
      const unexpected = skipped.filter(({ screen }) => !knownGaps[viewport]?.includes(screen));
      expect(unexpected, "screens that should have rendered").toEqual([]);
    });
  });
}
