import { useState } from 'react';
import { t } from '@/lib/locale';
import { Header, KeySignal, List, Softkeys, step, useKey, useSoft } from '../parts';
import { PhoneData, Theme, View } from '../types';

interface Props {
  data: PhoneData;
  signal: KeySignal | null;
  go: (view: View) => void;
  theme: Theme;
}

// remembered between visits, like the real menu
let lastPick = 0;

const ITEMS: { view: View; label: string; icon: string; evidence?: boolean }[] = [
  { view: { name: 'inbox' }, label: 'ui_inbox', icon: '#d9a441', evidence: true },
  { view: { name: 'job' }, label: 'ui_job', icon: '#5aa3c7', evidence: true },
  { view: { name: 'contacts' }, label: 'ui_contacts', icon: '#b48ac9' },
  { view: { name: 'number' }, label: 'ui_my_number', icon: '#8fa3b0' },
  { view: { name: 'snake' }, label: 'ui_snake', icon: '#7fb069' },
  { view: { name: 'destroy' }, label: 'ui_destroy', icon: '#c76a5a' },
];

const Menu = ({ data, signal, go, theme }: Props) => {
  // a seized phone: only what is on it
  const items = data.evidence ? ITEMS.filter((i) => i.evidence) : ITEMS;
  const [picked, setPicked] = useState(Math.min(lastPick, items.length - 1));
  const [soft, move] = useSoft(true);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'select') go(soft === 'left' ? items[picked].view : { name: 'home' });
    else if (key === 'back') go({ name: 'home' });
    else {
      const next = step(picked, items.length, key);
      if (!data.evidence) lastPick = next;
      setPicked(next);
    }
  });

  return (
    <>
      <Header left={t('ui_menu')} right={`${picked + 1}/${items.length}`} />
      <List
        rows={5}
        selected={picked}
        items={items.map((item, i) => ({
          key: i,
          title: t(item.label),
          side: i === 0 && data.unread > 0 ? String(data.unread) : undefined,
          icon: theme === 'color' ? item.icon : undefined,
        }))}
      />
      <Softkeys left={t('ui_select')} right={t('ui_back')} picked={soft} />
    </>
  );
};

export default Menu;
