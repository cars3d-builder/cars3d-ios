// Minimal desktop shell for the Nitro Horizon web game.
// It always loads the LIVE url, so every deploy of the game reaches this app
// without shipping a new build. No local game bundle, no auto-updater needed.
const { app, BrowserWindow, Menu, shell } = require('electron');
const path = require('path');
const fs = require('fs');

const DEFAULT_URL = 'https://cars-loop.pages.dev/';

function readConfig() {
  try {
    const p = path.join(__dirname, 'config.json');
    const cfg = JSON.parse(fs.readFileSync(p, 'utf8'));
    return cfg && typeof cfg === 'object' ? cfg : {};
  } catch (_) {
    return {};
  }
}

const cfg = readConfig();
const GAME_URL = typeof cfg.url === 'string' && cfg.url ? cfg.url : DEFAULT_URL;
// Default to the lighter rendering profile: this is meant for a modest laptop.
const PERF = cfg.perf !== false;

app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');
if (PERF) {
  // Keep the compositor honest on integrated graphics without changing the art.
  app.commandLine.appendSwitch('disable-frame-rate-limit', 'false');
  app.commandLine.appendSwitch('enable-gpu-rasterization');
}

let win = null;

function createWindow() {
  win = new BrowserWindow({
    width: 1280,
    height: 720,
    minWidth: 960,
    minHeight: 540,
    backgroundColor: '#05070f',
    autoHideMenuBar: true,
    show: false,
    title: 'سباق السيارات',
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false,
      backgroundThrottling: false
    }
  });

  Menu.setApplicationMenu(null);
  win.once('ready-to-show', () => win.show());
  win.loadURL(GAME_URL);

  // F11 toggles fullscreen; Ctrl+R reloads the live game.
  win.webContents.on('before-input-event', (event, input) => {
    if (input.type !== 'keyDown') return;
    if (input.key === 'F11') { win.setFullScreen(!win.isFullScreen()); event.preventDefault(); }
    if (input.control && input.key.toLowerCase() === 'r') { win.loadURL(GAME_URL); event.preventDefault(); }
  });

  // Keep every link inside the app instead of opening a browser window.
  win.webContents.setWindowOpenHandler(({ url }) => {
    win.loadURL(url);
    return { action: 'deny' };
  });

  win.webContents.on('did-fail-load', (_e, code, desc, url, isMainFrame) => {
    if (!isMainFrame || code === -3) return; // -3 = aborted (navigation replaced)
    const html = `<html><body style="background:#0a0f1a;color:#fff;font:16px system-ui;display:flex;align-items:center;justify-content:center;height:100vh;margin:0;text-align:center"><div><h2>مفيش اتصال بالإنترنت</h2><p style="opacity:.8">${desc} (${code})</p><p style="opacity:.6">اضغط Ctrl+R للمحاولة تاني</p></div></body></html>`;
    win.loadURL('data:text/html;charset=utf-8,' + encodeURIComponent(html));
  });
}

app.whenReady().then(createWindow);
app.on('window-all-closed', () => app.quit());
app.on('activate', () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
