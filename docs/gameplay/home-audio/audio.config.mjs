// Local diagnostic only. Run from the repository root with the built Web package.
import config from '../../playwright.config.mjs';
if (process.env.HOSTING_URL) throw new Error('Audio diagnostic requires loopback');
export default {
  ...config, testDir: '.', testMatch: 'home-audio.spec.mjs', reporter: 'list',
  webServer: { ...config.webServer, cwd: process.cwd() },
  outputDir: '../grid-serial/audio-test',
  projects: config.projects.filter(p => p.name === 'mobile'),
};
