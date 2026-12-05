import { Buffer } from "node:buffer";
import { expect, test, type Locator } from "@playwright/test";
import { installFakeBackend } from "./fakeBackend";
import type { Bot, BotProfile } from "../src/lib/bots";

const makeProfile = (name: string): BotProfile => ({
  name,
  label: "",
  instructions: "",
  section: "",
  pinned: false,
  hidden: false,
  shape: "cloud",
  color: "Blue",
});
const roster: Bot[] = [
  { id: "s1", profile: { ...makeProfile("Cedar"), primary: true } },
  {
    id: "s2",
    profile: {
      ...makeProfile("Juniper"),
      hidden: true,
      label: "Documentation " + "W".repeat(102),
      section: "Publishing",
    },
  },
];

test.beforeEach(async ({ page }) => {
  await page.addInitScript(installFakeBackend, { conversations: ["Juniper"] });
  await page.goto("/");
  await expect(
    page.getByRole("textbox", { name: "Message ShadowCode" }),
  ).toBeVisible();
  // Use the normal fixture for session activation and all other app APIs. Only
  // the roster and its edit receipt are synthetic in these workflows.
  await page.evaluate((bots) => {
    const bridge = window.__SHADOW_TEST_TRANSPORT__!;
    const original = bridge.request.bind(bridge);
    bridge.request = async (path, method, body) => {
      if (method === "GET" && path === "/api/sessions/bots")
        return { bots: structuredClone(bots) };
      const route = /^\/api\/sessions\/(s[12])\/bot-profile$/.exec(path);
      if (method === "POST" && route) {
        const bot = bots.find((entry) => entry.id === route[1])!;
        bot.profile = structuredClone(
          (body as { profile: BotProfile }).profile,
        );
        return { id: bot.id, bots: structuredClone(bots) };
      }
      return original(path, method, body);
    };
  }, roster);
  await page.getByRole("button", { name: "Bots", exact: true }).click();
  await expect(page.getByTitle("Edit Cedar")).toBeVisible();
});

async function fitsHorizontally(element: Locator) {
  await expect(element).toBeVisible();
  const dimensions = await element.evaluate((el) => {
    const box = el.getBoundingClientRect();
    return {
      left: box.left,
      right: box.right,
      viewport: innerWidth,
      width: el.clientWidth,
      content: el.scrollWidth,
    };
  });
  expect(dimensions.left).toBeGreaterThanOrEqual(-1);
  expect(dimensions.right).toBeLessThanOrEqual(dimensions.viewport + 1);
  expect(dimensions.content).toBeLessThanOrEqual(dimensions.width + 1);
}

test("at 390px the finder restores keyboard focus and opens a hidden bot by role", async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  const opener = page.getByRole("button", { name: "Find a bot" });
  await opener.focus();
  await opener.press("Enter");
  const finder = page.getByRole("dialog", { name: "Find a bot" });
  const input = finder.getByRole("searchbox", { name: "Search bots" });
  await expect(input).toBeFocused();
  await input.fill("publishing documentation");
  const match = finder.getByRole("button", { name: /Juniper.*Hidden/ });
  await input.press("ArrowDown");
  await expect(match).toBeFocused();
  await fitsHorizontally(finder);
  await match.press("Escape");
  await expect(finder).toHaveCount(0);
  await expect(opener).toBeFocused();
  await opener.press("Enter");
  await input.fill("publishing");
  await input.press("Enter");
  await expect(page.getByTitle("Edit Juniper")).toBeVisible();
  await expect(page.getByRole("button", { name: "Show roster" })).toBeVisible();
  await fitsHorizontally(page.getByRole("region", { name: "Bots workspace" }));
  await fitsHorizontally(page.locator(".bot-chat-heading"));
});

test("at 390px the avatar editor crops real pixels and reopens the saved thumbnail", async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  const opener = page.getByTitle("Edit Cedar");
  await opener.focus();
  await opener.press("Enter");
  const editor = page.getByRole("dialog", { name: "Bot details" });
  await expect(editor.getByRole("textbox", { name: "Bot name" })).toBeFocused();
  const png = await page.evaluate(() => {
    const canvas = document.createElement("canvas");
    canvas.width = 300;
    canvas.height = 100;
    const ctx = canvas.getContext("2d")!;
    ["red", "lime", "blue"].forEach((color, index) => {
      ctx.fillStyle = color;
      ctx.fillRect(index * 100, 0, 100, 100);
    });
    return canvas.toDataURL("image/png").split(",")[1];
  });
  await editor.getByLabel("Avatar image file").setInputFiles({
    name: "colors.png",
    mimeType: "image/png",
    buffer: Buffer.from(png, "base64"),
  });
  const preview = editor.getByRole("img", { name: "Current avatar crop" });
  const centerPixel = (photo: Locator) =>
    photo.evaluate(async (el) => {
      const image = el as HTMLImageElement;
      await image.decode();
      const canvas = document.createElement("canvas");
      canvas.width = canvas.height = 1;
      const ctx = canvas.getContext("2d")!;
      ctx.drawImage(image, 80, 80, 1, 1, 0, 0, 1, 1);
      const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data;
      return [
        image.naturalWidth,
        image.naturalHeight,
        r > 200,
        g > 200,
        b > 200,
      ];
    });
  await expect
    .poll(() => centerPixel(preview))
    .toEqual([160, 160, false, true, false]);
  const position = editor.getByRole("slider", { name: "Horizontal position" });
  await position.focus();
  await position.press("End");
  await expect(position).toHaveAttribute("aria-valuetext", "100%");
  await expect
    .poll(() => centerPixel(preview))
    .toEqual([160, 160, false, false, true]);
  await fitsHorizontally(editor);
  await fitsHorizontally(editor.getByRole("group", { name: "Photo framing" }));
  await editor.getByRole("button", { name: "Save", exact: true }).click();
  await expect(editor).toHaveCount(0);
  await expect(opener).toBeFocused();
  await opener.press("Enter");
  const saved = editor.locator(".bot-portrait img");
  await expect(saved).toHaveAttribute("src", /^data:image\/jpeg;base64,/);
  expect(await centerPixel(saved)).toEqual([160, 160, false, false, true]);
});

test("the Finder search placeholder meets ordinary-text contrast in each theme", async ({
  page,
}) => {
  await page.getByRole("button", { name: "Find a bot" }).click();
  const input = page.getByRole("searchbox", { name: "Search bots" });
  for (const theme of ["light", "dark"]) {
    const contrast = await input.evaluate((element, theme) => {
      document.documentElement.dataset.theme = theme;
      const placeholder = getComputedStyle(element, "::placeholder");
      const surface = getComputedStyle(
        element.closest(".bot-search-field")!,
      ).backgroundColor;
      const canvas = document.createElement("canvas");
      canvas.width = 2;
      canvas.height = 1;
      const ctx = canvas.getContext("2d")!;
      ctx.fillStyle = surface;
      ctx.fillRect(0, 0, 2, 1);
      ctx.globalAlpha = Number(placeholder.opacity);
      ctx.fillStyle = placeholder.color;
      ctx.fillRect(0, 0, 1, 1);
      const pixels = ctx.getImageData(0, 0, 2, 1).data;
      const luminance = (offset: number) =>
        [0.2126, 0.7152, 0.0722].reduce((sum, weight, i) => {
          const channel = pixels[offset + i] / 255;
          return (
            sum +
            weight *
              (channel <= 0.04045
                ? channel / 12.92
                : ((channel + 0.055) / 1.055) ** 2.4)
          );
        }, 0);
      const text = luminance(0),
        background = luminance(4);
      return (
        (Math.max(text, background) + 0.05) /
        (Math.min(text, background) + 0.05)
      );
    }, theme);
    expect(contrast, theme).toBeGreaterThanOrEqual(4.5);
  }
});
