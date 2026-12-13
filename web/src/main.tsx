import React from 'react';
import ReactDOM from 'react-dom/client';
import '@fontsource/tiny5/400.css';
import '@fontsource/vt323/400.css';
import App from './components/App';
import { isEnvBrowser } from './utils/misc';
import './index.css';

// The page is laid out at 384 x 320. On the phone it is drawn larger (see modules/screen/client.lua),
// so it is zoomed to fill whatever size it gets: the text stays sharp up close
if (!isEnvBrowser()) {
  const fit = () => { document.documentElement.style.zoom = String(window.innerWidth / 384); };
  fit();
  window.addEventListener('resize', fit);
}

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
);
