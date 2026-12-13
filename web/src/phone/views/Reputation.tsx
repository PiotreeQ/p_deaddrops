import { t } from '@/lib/locale';
import { Header, KeySignal, Softkeys, useKey } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  signal: KeySignal | null;
  go: (view: View) => void;
}

const BLOCKS = 10;

const Reputation = ({ data, signal, go }: Props) => {
  useKey(signal, (key) => {
    if (key === 'back' || key === 'select') go({ name: 'menu' });
  });

  const rep = data.reputation;
  const filled = rep && rep.next ? Math.round((rep.points / rep.next) * BLOCKS) : BLOCKS;

  return (
    <>
      <Header left={t('ui_reputation')} />
      {rep && (
        <div className="rep">
          <div className="rep-level">{t('ui_level', rep.level)}</div>
          <div className="rep-bar">
            {Array.from({ length: BLOCKS }, (_, i) => <i key={i} className={i < filled ? 'on' : ''} />)}
          </div>
          <div>{rep.next ? t('ui_points', rep.points, rep.next) : t('ui_points_max', rep.points)}</div>
          <div>{t('ui_jobs_done', rep.done)}</div>
        </div>
      )}
      <Softkeys right={t('ui_back')} picked="right" />
    </>
  );
};

export default Reputation;
