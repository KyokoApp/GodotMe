const { chromium } = require('playwright');
(async () => {
  const browser = await chromium.launch({executablePath: '/usr/bin/google-chrome', headless: true,
    args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader']});
  const page = await browser.newPage({ viewport: { width: 640, height: 360 }});
  const messages = [];
  page.on('console', m => { const text = m.text(); messages.push(text); console.log('CONSOLE', text); });
  page.on('pageerror', e => console.log('PAGEERROR', e.message));
  const waitFor = async (marker, ms = 120000) => {
    await page.waitForFunction(marker => window.__logs && window.__logs.some(s => s.includes(marker)), marker, {timeout: ms});
  };
  await page.exposeFunction('__testLog', s => {});
  page.on('console', m => page.evaluate(s => { (window.__logs ||= []).push(s); }, m.text()).catch(() => {}));
  try {
    await page.goto('http://127.0.0.1:8000/', {waitUntil:'domcontentloaded'});
    await waitFor('WEBTEST_ZHAO_OK');
    await page.mouse.click(320, 180); // No GPU here: never wait for quiet frames.
    await page.waitForTimeout(3000);
    for (const [key, code] of [['w',87],['a',65],['s',83],['d',68]]) {
      await page.keyboard.down(key); await waitFor('WEBTEST_MOVE_' + code, 30000); await page.keyboard.up(key);
      await page.waitForTimeout(400);
    }
    await page.waitForTimeout(1000);
    await page.keyboard.press('q'); await waitFor('WEBTEST_Q_true', 30000);
    await waitFor('WEBTEST_READY', 120000);
    await page.evaluate(() => window.__logs = window.__logs.filter(s => !s.includes('WEBTEST_READY')));
    await page.keyboard.press('1'); await waitFor('WEBTEST_SKILL_0', 30000);
    await page.keyboard.down('f'); await waitFor('WEBTEST_F_CHARGE_true', 30000);
    await page.waitForTimeout(600); await page.keyboard.up('f'); await waitFor('WEBTEST_F_RELEASE_true', 30000);
    await waitFor('WEBTEST_PROJECTILE_0', 30000);
    await waitFor('WEBTEST_READY', 120000);
    await page.keyboard.press('2'); await waitFor('WEBTEST_SKILL_1', 30000);
    // Clear previous charge marker to ensure the second throw really starts.
    await page.evaluate(() => window.__logs = window.__logs.filter(s => !s.includes('WEBTEST_F_CHARGE_')));
    await page.keyboard.down('f'); await waitFor('WEBTEST_F_CHARGE_true', 30000);
    await page.waitForTimeout(600); await page.keyboard.up('f');
    await waitFor('WEBTEST_PROJECTILE_1', 30000);
    await page.screenshot({path:'/tmp/web-test.png'});
    if (messages.some(m => /SCRIPT ERROR|Parse Error|Zhao FBX import failed|Zhao texture directory is missing/.test(m))) throw Error('Godot runtime error in log');
    console.log('WEBTEST_ALL_OK');
  } catch (e) {
    await page.screenshot({path:'/tmp/web-test.png'}).catch(() => {});
    console.error('WEBTEST_FAILED', e.stack);
    throw e;
  } finally { await browser.close(); }
})().catch(() => process.exit(1));
