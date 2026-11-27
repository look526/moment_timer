const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');

const root = path.resolve(__dirname, '..');
const output = path.join(root, 'output', 'screenshots');
fs.mkdirSync(output, { recursive: true });
let browser;

(async () => {
  browser = await chromium.launch({
    headless: true,
    executablePath: process.env.CHROMIUM_PATH,
  });
  const errors = [];
  for (const [name, width, height] of [
    ['phone', 390, 844],
    ['phone-small', 320, 568],
    ['phone-compact', 360, 640],
    ['phone-short', 390, 720],
    ['pad', 1194, 834],
    ['pad-portrait', 834, 1194],
  ]) {
    const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1 });
    page.on('pageerror', (error) => errors.push(error.message));
    await page.goto('http://127.0.0.1:8877');
    await page.locator('flt-glass-pane').waitFor({ state: 'attached' });
    await page.waitForTimeout(3500);
    await page.screenshot({ path: path.join(output, `${name}.png`) });
    const placeholder = page.locator('flt-semantics-placeholder');
    if (await placeholder.count()) await placeholder.evaluate((element) => element.click());
    await page.waitForTimeout(500);
    fs.writeFileSync(path.join(output, `${name}.yml`), await page.locator('body').ariaSnapshot());
    if (name === 'phone' || name === 'pad') {
      await page.getByRole('button', { name: '分组训练', exact: true }).click();
      await page.waitForTimeout(500);
      await page.screenshot({ path: path.join(output, `${name}-groups.png`) });
      await page.getByRole('button', { name: '开始', exact: true }).first().click();
      await page.waitForTimeout(500);
      await page.screenshot({ path: path.join(output, `${name}-running.png`) });
      if (name === 'phone') console.log(await page.locator('body').ariaSnapshot());
      await page.getByRole('button', { name: '暂停', exact: true }).click();
      await page.waitForTimeout(300);
      await page.screenshot({ path: path.join(output, `${name}-paused.png`) });
    }
    await page.close();
  }
  console.log(JSON.stringify({ screenshots: output, errors }, null, 2));
  await browser.close();
  if (errors.length) process.exitCode = 1;
})().catch(async (error) => {
  await browser?.close();
  console.error(error);
  process.exitCode = 1;
});
