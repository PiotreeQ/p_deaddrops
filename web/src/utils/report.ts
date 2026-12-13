import { isEnvBrowser } from './misc';

// The page runs as a DUI: GetParentResourceName may be missing there, the address still names the resource
const resource = (window as any).GetParentResourceName
  ? (window as any).GetParentResourceName()
  : location.hostname.replace('cfx-nui-', '') || 'p_deaddrops';

/** Tells Lua what was picked on the phone (modules/screen/client.lua, the 'phone' callback) */
export const report = (data: Record<string, unknown>) => {
  if (isEnvBrowser()) {
    console.log('[phone]', data);
    return;
  }
  fetch(`https://${resource}/phone`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data),
  }).catch(() => {});
};
