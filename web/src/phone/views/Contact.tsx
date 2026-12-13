import { t } from '@/lib/locale';
import { Header, KeySignal, Softkeys, useKey } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  id: string;
  signal: KeySignal | null;
  go: (view: View) => void;
}

const BLOCKS = 10;

/** One contact: the level, how far to the next one, the jobs done for them */
const Contact = ({ data, id, signal, go }: Props) => {
  useKey(signal, (key) => {
    if (key === 'back' || key === 'select') go({ name: 'contacts' });
  });

  const c = data.reputation?.contacts.find((x) => x.id === id);
  const filled = c && c.next ? Math.round((c.points / c.next) * BLOCKS) : BLOCKS;

  return (
    <>
      <Header left={c?.name ?? t('ui_contacts')} />
      {c && (
        <div className="rep">
          <div className="rep-level">{t('ui_level', c.level)}</div>
          <div className="rep-bar">
            {Array.from({ length: BLOCKS }, (_, i) => <i key={i} className={i < filled ? 'on' : ''} />)}
          </div>
          <div>{c.next ? t('ui_points', c.points, c.next) : t('ui_points_max', c.points)}</div>
          <div>{t('ui_jobs_done', c.done)}</div>
        </div>
      )}
      <Softkeys right={t('ui_back')} picked="right" />
    </>
  );
};

export default Contact;
