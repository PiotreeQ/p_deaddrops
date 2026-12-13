import { useState } from 'react';
import { t } from '@/lib/locale';
import { report } from '@/utils/report';
import { Header, KeySignal, List, Softkeys, step, useKey, useSoft } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  id: number;
  signal: KeySignal | null;
  go: (view: View) => void;
  wait: () => void;
}

type Action = 'accept' | 'decline' | 'delete' | 'clear';

/** What can be done with a message: answer its offer, delete it, or delete the texts of finished jobs */
const Options = ({ data, id, signal, go, wait }: Props) => {
  const [picked, setPicked] = useState(0);
  const message = data.messages.find((m) => m.id === id);
  const actions: Action[] = [];
  if (message?.offer) actions.push('accept', 'decline');
  actions.push('delete');
  if (data.messages.some((m) => m.done)) actions.push('clear');
  const index = Math.min(picked, actions.length - 1);

  const [soft, move] = useSoft(true);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'back' || (key === 'select' && soft === 'right')) return go(message ? { name: 'message', id } : { name: 'inbox' });
    if (key !== 'select') return setPicked(step(index, actions.length, key));
    const action = actions[index];
    if (action === 'delete') {
      report({ type: 'delete', id });
      return go({ name: 'inbox' });
    }
    if (action === 'clear') {
      report({ type: 'delete' });
      return go({ name: 'inbox' });
    }
    // the offer may have run out while the menu was open
    if (!message?.offer) return go({ name: 'message', id });
    if (action === 'accept') {
      wait();
      report({ type: 'accept', offer: message.offer });
    } else {
      report({ type: 'decline', offer: message.offer });
      go({ name: 'inbox' });
    }
  });

  const titles: Record<Action, string> = {
    accept: t('ui_accept'),
    decline: t('ui_decline'),
    delete: t('ui_delete'),
    clear: t('ui_delete_done'),
  };

  return (
    <>
      <Header left={t('ui_options')} />
      <List rows={4} selected={index} items={actions.map((a) => ({ key: a, title: titles[a] }))} />
      <Softkeys left={t('ui_select')} right={t('ui_back')} picked={soft} />
    </>
  );
};

export default Options;
