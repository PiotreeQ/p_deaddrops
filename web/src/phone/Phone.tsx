import { useEffect, useRef, useState } from 'react';
import { useNuiEvent } from '@/hooks/useNuiEvent';
import { setLocale, t } from '@/lib/locale';
import { KeySignal } from './parts';
import { Key, OpenData, PhoneData, Theme, View } from './types';
import Home from './views/Home';
import Menu from './views/Menu';
import Inbox from './views/Inbox';
import Message from './views/Message';
import Options from './views/Options';
import Job from './views/Job';
import Snake from './views/Snake';
import Contacts from './views/Contacts';
import Contact from './views/Contact';
import MyNumber from './views/MyNumber';
import Dial from './views/Dial';
import Destroy from './views/Destroy';

const EMPTY: PhoneData = { clock: '00:00', messages: [], unread: 0, job: false };

/** The burner phone's screen. Lua sends the data and every key press, the screen sends back what was picked */
const Phone = () => {
  // nothing is drawn before the first 'open': the same page is the resource's (invisible) NUI page too
  const [ready, setReady] = useState(false);
  const [theme, setTheme] = useState<Theme>('classic');
  const [data, setData] = useState<PhoneData>(EMPTY);
  const [view, setView] = useState<View>({ name: 'home' });
  const [signal, setSignal] = useState<KeySignal | null>(null);
  const [notice, setNotice] = useState<{ text: string; waiting?: boolean } | null>(null);
  const [dim, setDim] = useState(1);
  const deadline = useRef(0);
  const [now, setNow] = useState(Date.now());

  const apply = (d: PhoneData) => {
    // the job's time left is turned into a moment on our clock, then counted down here
    if (d.job) deadline.current = Date.now() + d.job.left * 1000;
    setData((old) => ({ ...old, ...d }));
  };

  useNuiEvent<OpenData>('open', (d) => {
    setLocale(d.locale);
    setTheme(d.theme);
    setReady(true);
    apply(d);
    setNotice(null);
    setView({ name: 'home' });
  });
  useNuiEvent<PhoneData>('data', apply);
  useNuiEvent<string>('clock', (clock) => setData((d) => ({ ...d, clock })));
  useNuiEvent<number>('dim', setDim);
  useNuiEvent('close', () => {
    setNotice(null);
    setView({ name: 'home' });
  });
  useNuiEvent<string>('notice', (text) => setNotice({ text }));
  useNuiEvent('accepted', () => {
    setNotice(null);
    setView({ name: 'job' });
  });
  useNuiEvent<Key>('key', (key) => {
    if (notice) {
      // any key closes a note, but nothing gets past "please wait"
      if (!notice.waiting) setNotice(null);
      return;
    }
    setSignal((s) => ({ key, n: (s?.n ?? 0) + 1 }));
  });

  // notes go away on their own
  useEffect(() => {
    if (!notice || notice.waiting) return;
    const timer = setTimeout(() => setNotice(null), 2500);
    return () => clearTimeout(timer);
  }, [notice]);

  useEffect(() => {
    if (!data.job) return;
    const timer = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(timer);
  }, [data.job]);

  const left = data.job ? Math.max(0, (deadline.current - now) / 1000) : 0;

  const markRead = (id: number) => {
    setData((d) => ({
      ...d,
      messages: d.messages.map((m) => (m.id === id ? { ...m, read: true } : m)),
      unread: Math.max(0, d.unread - 1),
    }));
  };

  const go = (next: View) => setView(next);
  const props = { data, signal, go };

  let screen;
  switch (view.name) {
    case 'menu': screen = <Menu {...props} theme={theme} />; break;
    case 'inbox': screen = <Inbox {...props} markRead={markRead} />; break;
    case 'message': screen = <Message {...props} id={view.id} />; break;
    case 'options': screen = <Options {...props} id={view.id} wait={() => setNotice({ text: t('ui_wait'), waiting: true })} />; break;
    case 'job': screen = <Job {...props} left={left} />; break;
    case 'snake': screen = <Snake signal={signal} go={go} />; break;
    case 'contacts': screen = <Contacts {...props} />; break;
    case 'contact': screen = <Contact {...props} id={view.id} />; break;
    case 'number': screen = <MyNumber {...props} />; break;
    case 'dial': screen = <Dial signal={signal} go={go} />; break;
    case 'destroy': screen = <Destroy signal={signal} go={go} />; break;
    default: screen = <Home {...props} left={left} />;
  }

  if (!ready) return null;
  return (
    <div className={`phone theme-${theme}`} style={{ filter: dim < 1 ? `brightness(${dim})` : undefined }}>
      {screen}
      {notice && <div className="notice"><div>{notice.text}</div></div>}
    </div>
  );
};

export default Phone;
