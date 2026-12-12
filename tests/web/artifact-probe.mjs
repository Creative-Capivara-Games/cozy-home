// Metadata/negative-transport probes use Playwright's Node HTTP client, not Chromium.
// Do not leave its process-wide agent with an idle connection for the next
// test context: a server FIN can race reuse and cause ECONNRESET. Browser
// navigation and asset requests still exercise normal persistent connections.
export function getArtifactResource(page, path) {
  return page.request.get(path, { headers: { Connection: 'close' } });
}
