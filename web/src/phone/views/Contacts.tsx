import { useState } from 'react';
import { t } from '@/lib/locale';
import { Header, KeySignal, List, Softkeys, step, useKey, useSoft } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  signal: KeySignal | null;
  go: (view: View) => void;
}

/** The people on the other end, with how much each one trusts the player */
const Contacts = ({ data, signal, go }: Props) => {
  const list = data.reputation?.contacts ?? [];
  const [picked, setPicked] = useState(0);
  const index = Math.min(picked, Math.max(0, list.length - 1));
  const [soft, move] = useSoft(list.length > 0);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'back' || (key === 'select' && soft === 'right')) return go({ name: 'menu' });
    if (key === 'select' && list[index]) return go({ name: 'contact', id: list[index].id });
    setPicked(step(index, list.length, key));
  });

  return (
    <>
      <Header left={t('ui_contacts')} right={list.length > 0 ? `${index + 1}/${list.length}` : ''} />
      {list.length === 0 ? (
        <div className="empty">{t('ui_no_contacts')}</div>
      ) : (
        <List
          rows={4}
          selected={index}
          items={list.map((c) => ({ key: c.id, title: c.name, side: t('ui_level_short', c.level) }))}
        />
      )}
      <Softkeys left={list.length > 0 ? t('ui_open') : ''} right={t('ui_back')} picked={soft} />
    </>
  );
};

export default Contacts;
