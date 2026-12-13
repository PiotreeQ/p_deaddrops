import { useState } from 'react';
import { t } from '@/lib/locale';
import { report } from '@/utils/report';
import { Header, KeySignal, List, Softkeys, step, useKey, useSoft } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  signal: KeySignal | null;
  go: (view: View) => void;
  markRead: (id: number) => void;
}

const Inbox = ({ data, signal, go, markRead }: Props) => {
  const [picked, setPicked] = useState(0);
  const list = data.messages;
  // the texts of finished jobs can go in one go: a row after the last message
  const done = data.evidence ? 0 : list.filter((m) => m.done).length;
  const rows = list.length + (done > 0 ? 1 : 0);
  const index = Math.min(picked, Math.max(0, rows - 1));
  const onClear = done > 0 && index === list.length;
  const [soft, move] = useSoft(rows > 0);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'back' || (key === 'select' && soft === 'right')) return go({ name: 'menu' });
    if (key === 'select') {
      if (onClear) {
        report({ type: 'delete' });
        return setPicked(0);
      }
      const message = list[index];
      if (!message) return;
      if (!message.read) {
        markRead(message.id);
        report({ type: 'read', id: message.id });
      }
      return go({ name: 'message', id: message.id });
    }
    setPicked(step(index, rows, key));
  });

  const items = list.map((m) => ({ key: m.id, title: m.from, side: m.time, sub: m.title, mark: !m.read }));
  if (done > 0) items.push({ key: -1, title: t('ui_delete_done'), side: `${done}`, sub: '', mark: false });

  return (
    <>
      <Header left={t('ui_inbox')} right={list.length > 0 && !onClear ? `${index + 1}/${list.length}` : ''} />
      {rows === 0 ? (
        <div className="empty">{t('ui_no_messages')}</div>
      ) : (
        <List rows={3} selected={index} items={items} />
      )}
      <Softkeys left={rows > 0 ? (onClear ? t('ui_delete') : t('ui_open')) : ''} right={t('ui_back')} picked={soft} />
    </>
  );
};

export default Inbox;
