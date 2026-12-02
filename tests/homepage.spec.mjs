import {test, expect} from "@playwright/test";
const url = "http://127.0.0.1:18985/";
test.use({locale:"en-US", colorScheme:"light"});
test("homepage preferences and command copy", async ({page, context}) => {
  await context.grantPermissions(["clipboard-read","clipboard-write"]);
  await page.goto(url);
  await expect(page.locator("html")).toHaveAttribute("data-kit-ready","true");
  await expect(page.locator("html")).toHaveAttribute("lang","en");
  await expect(page.locator("html")).toHaveAttribute("data-theme","light");
  const install = "raco pkg install --auto --name loom-dev https://github.com/turlamai/loom.git#v0.0.1";
  await expect(page.locator("#install-command")).toHaveText(install);
  expect((await page.locator("#quickstart-command").textContent()).split("\n")[0]).toBe(install);
  for (const id of ["install-command","quickstart-command"]) {
    const code = await page.locator("#"+id).textContent();
    await page.locator('[data-loom-copy="'+id+'"]').click();
    await expect(page.locator("#"+id+"-status")).toHaveText("Copied");
    expect(await page.evaluate(()=>navigator.clipboard.readText())).toBe(code);
  }
  await page.locator(".kit-theme-toggle").click();
  await expect(page.locator("html")).toHaveAttribute("data-theme","dark");
  await page.locator(".kit-lang-btn").click();
  await page.locator('[data-kit-lang="zh"]').click();
  await expect(page.locator("html")).toHaveAttribute("lang","zh-CN");
  await expect(page.locator("#install-command-status")).toBeEmpty();
  await page.reload();
  await expect(page.locator("html")).toHaveAttribute("lang","zh-CN");
  await expect(page.locator("html")).toHaveAttribute("data-theme","dark");
});
test("clipboard failure selects code for manual copy", async ({page}) => {
  await page.addInitScript(()=>Object.defineProperty(navigator,"clipboard",{value:{writeText:async()=>{throw Error("denied")}}}));
  await page.goto(url);
  await page.locator('[data-loom-copy="quickstart-command"]').click();
  await expect(page.locator("#quickstart-command-status")).toHaveText("Copy the selected code manually");
  expect(await page.evaluate(()=>window.getSelection().toString())).toBe(await page.locator("#quickstart-command").textContent());
});
test("mobile layout and legacy Chinese URL", async ({page}) => {
  await page.setViewportSize({width:375,height:812});
  await page.goto(url+"zh.html");
  await expect(page.locator("html")).toHaveAttribute("data-kit-ready","true");
  await expect(page.locator("html")).toHaveAttribute("lang","zh-CN");
  expect(await page.evaluate(()=>document.documentElement.scrollWidth)).toBeLessThanOrEqual(375);
});
