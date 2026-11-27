const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');

const output = path.resolve(__dirname, '../output/screenshots');
fs.mkdirSync(output, { recursive: true });
let browser;

(async () => {
  browser = await chromium.launch({
    headless: true,
    executablePath: process.env.CHROMIUM_PATH,
  });
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  async function ready() {
    await page.locator('flt-glass-pane').waitFor({ state: 'attached' });
    await page.waitForTimeout(1500);
    const placeholder = page.locator('flt-semantics-placeholder');
    if (await placeholder.count()) await placeholder.evaluate((element) => element.click());
    await page.getByRole('button', { name: '设置', exact: true }).waitFor();
  }
  async function tap(name) {
    await page.getByRole('button', { name, exact: true }).click();
    await page.waitForTimeout(250);
  }
  async function shot(name) {
    await page.screenshot({ path: path.join(output, `${name}.png`) });
  }

  await page.goto('http://127.0.0.1:8877');
  await ready();
  const startBox = await page.getByRole('button', { name: '开始计时', exact: true }).boundingBox();
  assert(startBox.y >= 0 && startBox.y + startBox.height < 844 - 72);
  await tap('5 分钟');
  await tap('开始计时');
  const movingFrames = [];
  for (let i = 0; i < 3; i++) {
    movingFrames.push(await page.screenshot());
    await page.waitForTimeout(80);
  }
  assert.notDeepEqual(movingFrames[0], movingFrames[1], 'dial must repaint between second boundaries');
  assert.notDeepEqual(movingFrames[1], movingFrames[2], 'dial must keep repainting');
  await tap('暂停');
  await page.waitForTimeout(400);
  const pausedFrame = await page.screenshot();
  await page.waitForTimeout(100);
  assert.deepEqual(await page.screenshot(), pausedFrame, 'paused dial must stop moving');
  assert.match(await page.locator('body').ariaSnapshot(), /已暂停/);
  await page.reload();
  await ready();
  assert.equal(await page.getByRole('button', { name: '继续计时', exact: true }).count(), 1);
  await tap('继续计时');
  await tap('结束计时');
  await page.getByRole('button', { name: '结束计时', exact: true }).last().click();
  await page.waitForTimeout(300);
  await tap('记录');
  assert.match(await page.locator('body').ariaSnapshot(), /提前结束/);
  await shot('phone-history');
  await tap('设置');
  await shot('phone-settings');
  await page.getByRole('button', { name: /^结束铃声/ }).click();
  await page.waitForTimeout(300);
  await page.getByRole('button', { name: '电子提示', exact: true }).click();
  await shot('phone-tone-picker');
  await tap('关闭铃声选择');
  assert.match(await page.locator('body').ariaSnapshot(), /电子提示/);
  await tap('计时');
  await tap('分组训练');
  await tap('新建');
  await tap('保存分组');
  assert.match(await page.locator('body').ariaSnapshot(), /请输入分组名称/);
  await page.getByRole('textbox', { name: '分组名称', exact: true }).click();
  await page.keyboard.insertText('晨间节奏');
  await page.waitForTimeout(300);
  assert.doesNotMatch(await page.locator('body').ariaSnapshot(), /请输入分组名称/);
  await tap('添加阶段');
  await shot('phone-editor');
  await tap('保存分组');
  assert.match(await page.locator('body').ariaSnapshot(), /晨间节奏/);
  await tap('单次计时');
  await tap('设置时长');
  await shot('phone-duration');
  assert.deepEqual(errors, []);
  console.log('PASS: visible start button, sub-second dial animation, paused dial stability, preset, start, pause, reload restoration, resume, stop confirmation, history, settings, tone selection, group validation, group save, duration picker.');
  await browser.close();
})().catch(async (error) => {
  await browser?.close();
  console.error(error);
  process.exitCode = 1;
});
