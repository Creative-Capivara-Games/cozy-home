import { chromium } from 'playwright';
import { strict as assert } from 'node:assert';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const file=resolve(process.argv[2]||'build/Cozy-Home-UI.html');
const browser=await chromium.launch();
try {
  const page=await browser.newPage({hasTouch:true});
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  page.on('request',r=>{if (/^https?:/.test(r.url())) errors.push(r.url())});
  page.setDefaultTimeout(2400);
  const url=pathToFileURL(file).href;
  for (const [width,height] of [[320,568],[390,844],[360,640],[375,812],[412,915]]) {
    await page.setViewportSize({width,height});
    await page.goto(url);
    const phone=page.frameLocator('#phone');
    const at=selector=>phone.locator(selector);
    const tap=selector=>at(selector).tap();
    async function check() {
      const bad=await at('button:visible').evaluateAll(buttons=>buttons.filter(b=>{
        const r=b.getBoundingClientRect();
        return r.width<43.99||r.height<43.99||r.top<0||r.bottom>innerHeight||
          r.left<0||r.right>innerWidth||!b.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2));
      }).map(b=>b.id||b.outerHTML.slice(0,60)));
      assert.deepEqual(bad,[]);
    }
    await at('#dock').waitFor();
    await check();
    await tap('#view');
    await tap('#back');
    await tap('#settings');
    await tap('#music');
    await tap('#ok');
    await tap('#village');
    await tap('#return');
    await tap('#decorate');
    await check();
    const top=(await at('#done').boundingBox()).y;
    assert.ok((await at('#tray').boundingBox()).y>=height/2+width*0.375);
    await tap('#in');
    await tap('#out');
    await tap('#hits [aria-label="Selecionar Planta"]');
    await check();
    await tap('#choices .primary');
    assert.equal(await at('#plant').getAttribute('transform'),'translate(173.5 34)');
    await tap('#undo');
    await tap('#tiles button:nth-child(4)');
    await tap('#choices .primary');
    assert.equal(await at('.tile.stored').count(),2);
    await check();
    await tap('#undo');
    await tap('#tiles button:first-child');
    await tap('#choices button:first-child');
    await tap('#tiles button:first-child');
    assert.equal(await at('.tile.stored').count(),0);
    await tap('#colors');
    await check();
    assert.equal((await at('#done').boundingBox()).y,top);
    await tap('#palette button:last-child');
    assert.equal(await at('#wall-base rect').evaluate(e=>getComputedStyle(e).fill),'rgb(186, 166, 216)');
    await tap('#fabric');
    await tap('#palette button:nth-child(6)');
    await tap('#done');
    assert.equal(await at('#sofa .upholstery').evaluate(e=>getComputedStyle(e).fill),'rgb(85, 170, 162)');
    await check();
    console.log(width,height,'OK');
  }
  await page.setViewportSize({width:1280,height:720});
  await page.goto(url);
  await page.frameLocator('#home').locator('#decorate').click();
  await page.frameLocator('#edit').locator('#colors').click();
  await page.locator('#large').click();
  assert.equal((await page.locator('#home').boundingBox()).width,390);
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),1280);
  assert.deepEqual(errors,[]);
  console.log('Desktop comparison OK');
  if(process.argv[3]){
    await page.setViewportSize({width:1344,height:1110});
    await page.goto(url);
    await page.screenshot({path:process.argv[3],fullPage:true});
    if (process.argv[4]) {
      await page.setViewportSize({width:1088,height:850});
      await page.locator("#small").click();
      const edit=page.frameLocator("#edit");
      await edit.locator("#colors").click();
      await edit.locator("#palette button:nth-child(5)").click();
      await edit.locator("#fabric").click();
      await edit.locator("#palette button:nth-child(4)").click();
      await page.screenshot({path:process.argv[4],fullPage:true});
    }
  }
} finally {
  await browser.close();
}
