import { useEffect } from 'react';
import Phone from '@/phone/Phone';
import { debugData } from '@/utils/debugData';
import { isEnvBrowser } from '@/utils/misc';
import { OpenData, Key } from '@/phone/types';
import en from '../../../locales/en.json';

// browser preview (pnpm start): sample data, arrows / Enter / Backspace work on the keyboard
debugData<OpenData>([{
  action: 'open',
  data: {
    theme: (new URLSearchParams(location.search).get('theme') as OpenData['theme']) || 'classic',
    locale: en,
    clock: '23:47',
    unread: 2,
    number: '4471',
    job: {
      title: 'Duo job', from: 'BROKER', step: 'Grab 2 packages', place: 'Grove St, Davis', left: 1320, stop: 1,
      code: '0815', role: 'Runner', invite: true, condition: 'Night only', tail: false,
    },
    reputation: {
      level: 2, points: 14, done: 6,
      contacts: [
        { id: 'broker', name: 'BROKER', level: 1, points: 2, next: 10, done: 1 },
        { id: 'fence', name: 'FENCE', level: 1, points: 0, next: 10, done: 0 },
        { id: 'fixer', name: 'FIXER', level: 3, points: 34, next: 60, done: 17 },
        { id: 'supplier', name: 'SUPPLIER', level: 2, points: 12, next: 30, done: 6 },
      ],
    },
    messages: [
      { id: 3, from: 'FIXER', time: '23:41', title: 'Courier job', read: false, offer: 3, body: 'Package waiting at Grove St, Davis. Take it where I say next. 15 min. Pays $2,400.' },
      { id: 2, from: 'SUPPLIER', time: '23:12', title: 'Buy offer', read: false, offer: 2, body: 'I have 3x Lockpick for $450. Leave the cash at Strawberry Ave, Davis. 15 min.' },
      { id: 1, from: 'FIXER', time: '22:58', title: 'Message', read: true, done: true, body: 'Pleasure doing business. Delete this.' },
    ],
  },
}], 300);

const KEYS: Record<string, Key> = {
  ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', Enter: 'select', Backspace: 'back', Escape: 'back',
};

const App = () => {
  useEffect(() => {
    if (!isEnvBrowser()) return;
    const onKey = (e: KeyboardEvent) => {
      const key = KEYS[e.key];
      if (key) window.dispatchEvent(new MessageEvent('message', { data: { action: 'key', data: key } }));
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  return <Phone />;
};

export default App;
