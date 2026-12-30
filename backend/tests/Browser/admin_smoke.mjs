// Run against a local Chrome instance started with --remote-debugging-port=9227.
// Uses only Node's built-in APIs. Does not sign in or modify marketplace data.
import assert from 'node:assert/strict';
import { writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const targets = await (await fetch('http://127.0.0.1:9227/json/list')).json();
const socket = new WebSocket(targets.find(target => target.type === 'page').webSocketDebuggerUrl);
await new Promise(resolve => socket.addEventListener('open', resolve, { once: true }));
let nextId = 0;
const pending = new Map();
socket.addEventListener('message', event => {
    const message = JSON.parse(event.data);
    if (message.id && pending.has(message.id)) {
        const { resolve, reject } = pending.get(message.id);
        pending.delete(message.id);
        if (message.error) reject(new Error(message.error.message));
        else resolve(message.result);
    }
});
const send = (method, params = {}) => new Promise((resolve, reject) => {
    const id = ++nextId;
    pending.set(id, { resolve, reject });
    socket.send(JSON.stringify({ id, method, params }));
});
const evaluate = async expression => {
    const result = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
    if (result.exceptionDetails) throw new Error(JSON.stringify(result.exceptionDetails));
    return result.result.value;
};
try {
    await send('Page.enable');
    await send('Page.navigate', { url: 'http://127.0.0.1:8000/' });
    await evaluate(`new Promise(resolve => {
        if (document.readyState === 'complete') resolve();
        else window.addEventListener('load', resolve, {once: true});
    })`);
    await evaluate('document.fonts.ready.then(() => true)');
    for (const width of [1440, 390, 320]) {
        await send('Emulation.setDeviceMetricsOverride', { width, height: 1100, deviceScaleFactor: 1, mobile: width < 700 });
        await evaluate('new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))');
        const layout = await evaluate(`({ width: innerWidth, content: document.documentElement.scrollWidth,
            heading: document.querySelector('h1').textContent, form: !!document.querySelector('#admin-sign-in form') })`);
        assert.ok(layout.form, 'Sign-in form must be present');
        assert.ok(layout.content <= layout.width, 'Horizontal overflow at ' + width + ': ' + JSON.stringify(layout));
        if (width < 700) {
            await evaluate("document.getElementById('menu-toggle').click()");
            assert.equal(await evaluate("document.getElementById('menu-toggle').getAttribute('aria-expanded')"), 'true');
            await evaluate("document.querySelector('.nav-item').click()");
            assert.equal(await evaluate("document.getElementById('menu-toggle').getAttribute('aria-expanded')"), 'false');
        }
        const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true });
        const path = join(tmpdir(), 'farmyerng-admin-' + width + '.png');
        await writeFile(path, Buffer.from(shot.data, 'base64'));
        console.log(JSON.stringify({ width, passed: true, screenshot: path }));
    }
} finally {
    await send('Browser.close');
    socket.close();
}
