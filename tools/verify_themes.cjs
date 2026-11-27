const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');

const output = path.resolve(__dirname, '../output/screenshots');
const accents = [
  ['jade', '松石绿'],
  ['sky', '晴空蓝'],
  ['rose', '玫瑰红'],
  ['iris', '鸢尾紫'],
  ['gold', '琥珀金'],
];
fs.mkdirSync(output, { recursive: true });
let browser;

(async () => {
  browser = await chromium.launch({
    headless: true,
    executablePath: process.env.CHROMIUM_PATH,
  });
  const errors = [];
  const context = await browser.newContext({
    viewport: { width: 390, height: 844 },
    colorScheme: 'light',
  });
  const page = await context.newPage();
  page.on('pageerror', (error) => errors.push(error.message));
  async function ready() {
    await page.locator('flt-glass-pane').waitFor({ state: 'attached' });
    await page.waitForTimeout(1200);
    const placeholder = page.locator('flt-semantics-placeholder');
    if (await placeholder.count()) {
      await placeholder.evaluate((element) => element.click());
    }
    await page.getByRole('button', { name: '设置', exact: true }).waitFor();
  }
  async function tap(name) {
    await page.getByRole('button', { name, exact: true }).click();
    await page.mouse.move(1, 1);
    if (name === '返回设置') {
      await page.getByRole('button', { name: /^主题设置/ }).waitFor();
    }
    await page.waitForTimeout(350);
  }
  async function chooseAccent(name) {
    await page.getByRole('radio', { name, exact: true }).click();
    await page.mouse.move(1, 1);
    await page.waitForTimeout(350);
    await page.getByRole('radio', { name, exact: true, checked: true }).waitFor();
  }
  async function openTheme() {
    await tap('设置');
    const row = page.getByRole('button', { name: /^主题设置/ });
    for (let i = 0; i < 8; i++) {
      const box = await row.boundingBox().catch(() => null);
      if (box && box.y >= 0 && box.y + box.height < page.viewportSize().height - 76) break;
      await page.mouse.move(page.viewportSize().width / 2, 300);
      await page.mouse.wheel(0, 280);
      await page.waitForTimeout(150);
    }
    await row.click();
    await page.getByRole('button', { name: '返回设置', exact: true }).waitFor();
    await page.waitForTimeout(350);
  }
  async function shot(name) {
    await page.screenshot({ path: path.join(output, `${name}.png`) });
  }

  await page.goto('http://127.0.0.1:8877');
  await ready();
  for (const [mode, label] of [['light', '浅色'], ['dark', '深色']]) {
    await openTheme();
    await tap(label);
    for (const [accent, name] of accents) {
      await chooseAccent(name);
      await shot(`theme-phone-${accent}-${mode}`);
      await tap('返回设置');
      assert.match(await page.locator('body').ariaSnapshot(), new RegExp(`${label} · ${name}`));
      await tap('计时');
      await shot(`theme-timer-${accent}-${mode}`);
      const start = await page.getByRole('button', { name: '开始计时', exact: true }).boundingBox();
      assert(start && start.y >= 0 && start.y + start.height < 844 - 72);
      await openTheme();
    }
    await tap('返回设置');
    await tap('计时');
  }

  await page.reload();
  await ready();
  await openTheme();
  await page.getByRole('radio', { name: '琥珀金', exact: true, checked: true }).waitFor();
  await tap('跟随系统');
  await page.emulateMedia({ colorScheme: 'light' });
  await page.waitForTimeout(400);
  const light = await page.screenshot();
  await page.emulateMedia({ colorScheme: 'dark' });
  await page.waitForTimeout(400);
  assert.notDeepEqual(await page.screenshot(), light, 'system brightness must update the theme live');
  await shot('theme-system-dark');

  await tap('浅色');
  await chooseAccent('晴空蓝');
  await page.setViewportSize({ width: 320, height: 568 });
  await page.waitForTimeout(400);
  await shot('theme-small-light');
  await tap('返回设置');
  await tap('计时');
  const smallStart = await page.getByRole('button', { name: '开始计时', exact: true }).boundingBox();
  assert(smallStart && smallStart.y >= 0 && smallStart.y + smallStart.height < 568 - 72);
  await shot('theme-small-timer');
  await page.setViewportSize({ width: 1194, height: 834 });
  await openTheme();
  await tap('深色');
  await chooseAccent('鸢尾紫');
  await shot('theme-pad-dark');
  await tap('返回设置');
  await tap('计时');
  await shot('theme-pad-timer-dark');
  await page.setViewportSize({ width: 834, height: 1194 });
  await openTheme();
  await tap('浅色');
  await chooseAccent('玫瑰红');
  await shot('theme-pad-portrait-light');
  assert.deepEqual(errors, []);
  console.log('PASS: all five accents in light/dark, visible start button, saved selections after reload, live system brightness, 320x568 phone, Pad landscape and portrait, no browser errors.');
  await browser.close();
})().catch(async (error) => {
  await browser?.close();
  console.error(error);
  process.exitCode = 1;
});
