import { t } from '@/lib/locale';
import { report } from '@/utils/report';
import { KeySignal, Softkeys, StatusBar, mmss, useKey, useSoft } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  signal: KeySignal | null;
  go: (view: View) => void;
  left: number; // seconds left on the job
}

const Home = ({ data, signal, go, left }: Props) => {
  const [soft, move] = useSoft(true);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'select') {
      if (soft === 'left') go({ name: 'menu' });
      else report({ type: 'close' });
    } else if (key === 'back') report({ type: 'close' });
  });

  let line = '';
  if (data.evidence) line = t('ui_evidence_line');
  else if (data.job) line = t('ui_home_job', mmss(left));
  else if (data.unread === 1) line = t('ui_new_message');
  else if (data.unread > 1) line = t('ui_new_messages', data.unread);

  return (
    <>
      <StatusBar />
      <div className="operator">{data.evidence ? t('ui_evidence', data.number ?? '') : t('ui_operator')}</div>
      <div className="clock">{data.clock}</div>
      <div className="home-line">{line}</div>
      <Softkeys left={t('ui_menu')} right={t('ui_exit')} picked={soft} />
    </>
  );
};

export default Home;
