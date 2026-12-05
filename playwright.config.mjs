import { defineConfig, devices } from '@playwright/test';

const remote = process.env.HOSTING_URL;
const baseURL = remote || 'http://127.0.0.1:8766';

export default defineConfig({
  testDir: './tests/web',
  fullyParallel: true,
  // Keep independent WebGL boots from competing during the hosted smoke test.
  workers: remote ? 1 : 2,
  timeout: 60_000,
  forbidOnly: !!process.env.CI,
  reporter: [['list'], ['html', { open: 'never' }]],
  use: {
    baseURL,
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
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
