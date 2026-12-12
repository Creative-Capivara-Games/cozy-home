import { setTimeout as delay } from 'node:timers/promises';

// One deliberately slow response to the actual CDP command, used only by the
// capture contract and storage regression. It never changes normal polling.
export async function delayNextCapture(visual) {
  const client = await visual.session();
  const send = client.send;
  let elapsed = 0;
  client.send = async function (method, params) {
    if (method !== 'Page.captureScreenshot') return send.call(client, method, params);
    client.send = send;
    const start = performance.now();
    const result = await send.call(client, method, params);
    await delay(5_250);
    elapsed = Math.round(performance.now() - start);
    return result;
  };
  return () => elapsed;
}
