import { defineConfig, devices } from '@playwright/test';
import { assertCaptureContract } from './tests/web/capture-contract.mjs';

const remote = process.env.HOSTING_URL;
const baseURL = remote || 'http://127.0.0.1:8766';
const evidence = {
  trace: { mode: 'retain-on-failure', screenshots: false },
  screenshot: 'off',
};
assertCaptureContract(evidence);

export default defineConfig({
  testDir: './tests/web',
  fullyParallel: true,
  // Serialize software WebGL sessions to avoid screenshot timeouts on shared CI runners.
  workers: 1,
  timeout: 60_000,
  forbidOnly: !!process.env.CI,
  reporter: [['list'], ['html', { open: 'never' }]],
  use: {
    baseURL,
    // Retain action traces and let the canonical fixture attach failure frames.
    ...evidence,
    launchOptions: {
      executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE,
      args: ['--enable-unsafe-swiftshader', '--use-gl=angle', '--use-angle=swiftshader'],
    },
  },
  projects: [
    { name: 'desktop', use: { ...devices['Desktop Chrome'], viewport: { width: 1280, height: 720 } } },
    {
      name: 'mobile',
      use: { ...devices['Pixel 7'], viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 },
    },
  ],
  webServer: remote ? undefined : {
    command: 'node tests/web/serve.mjs',
    url: baseURL,
    timeout: 10_000,
  },
});
