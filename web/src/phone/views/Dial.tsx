import { useState } from 'react';
import { t } from '@/lib/locale';
import { report } from '@/utils/report';
import { Header, KeySignal, Softkeys, useKey } from '../parts';
import { View } from '../types';

interface Props {
  signal: KeySignal | null;
  go: (view: View) => void;
}

/** Sends the duo job to a partner: up and down change a digit, left and right pick one, Enter sends */
const Dial = ({ signal, go }: Props) => {
  const [digits, setDigits] = useState([0, 0, 0, 0]);
  const [at, setAt] = useState(0);

  useKey(signal, (key) => {
    if (key === 'back') return go({ name: 'job' });
    if (key === 'select') {
      report({ type: 'invite', number: digits.join('') });
      return go({ name: 'job' });
    }
    if (key === 'left') return setAt((a) => Math.max(0, a - 1));
    if (key === 'right') return setAt((a) => Math.min(3, a + 1));
    const change = key === 'up' ? 1 : key === 'down' ? -1 : 0;
    setDigits((d) => d.map((v, i) => (i === at ? (v + change + 10) % 10 : v)));
  });

  return (
    <>
      <Header left={t('ui_invite')} />
      <p className="text small">{t('ui_dial_text')}</p>
      <div className="dial">
        <span>555-</span>
        {digits.map((d, i) => (
          <span key={i} className={i === at ? 'digit picked' : 'digit'}>{d}</span>
        ))}
      </div>
      <Softkeys left={t('ui_send')} right={t('ui_back')} picked="left" />
    </>
  );
};

export default Dial;
