import { useState } from 'react';
import { t } from '@/lib/locale';
import { report } from '@/utils/report';
import { Header, KeySignal, List, Softkeys, step, useKey, useSoft } from '../parts';
import { View } from '../types';

interface Props {
  signal: KeySignal | null;
  go: (view: View) => void;
}

/** Throws the phone away: the job and every message go with it */
const Destroy = ({ signal, go }: Props) => {
  const [picked, setPicked] = useState(0);

  const [soft, move] = useSoft(true);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'back' || (key === 'select' && soft === 'right')) return go({ name: 'menu' });
    if (key !== 'select') return setPicked(step(picked, 2, key));
    if (picked === 1) report({ type: 'destroy' });
    else go({ name: 'menu' });
  });

  return (
    <>
      <Header left={t('ui_destroy')} />
      <p className="text small">{t('ui_destroy_text')}</p>
      <List
        rows={2}
        selected={picked}
        items={[
          { key: 'no', title: t('ui_no') },
          { key: 'yes', title: t('ui_yes') },
        ]}
      />
      <Softkeys left={t('ui_select')} right={t('ui_back')} picked={soft} />
    </>
  );
};

export default Destroy;
