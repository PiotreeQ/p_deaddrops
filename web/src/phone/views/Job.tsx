import { useEffect, useRef, useState } from 'react';
import { t } from '@/lib/locale';
import { report } from '@/utils/report';
import { Header, KeySignal, Softkeys, mmss, useKey, useSoft } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  signal: KeySignal | null;
  go: (view: View) => void;
  left: number;
}

const LINE = 34; // one row of the job screen with its gap

/** The job: the stop, what to do, where. Up and down scroll when there is more to read */
const Job = ({ data, signal, go, left }: Props) => {
  const job = data.job;
  const box = useRef<HTMLDivElement>(null);
  const inner = useRef<HTMLDivElement>(null);
  const [scroll, setScroll] = useState(0);
  const [max, setMax] = useState(0);

  useEffect(() => {
    if (box.current && inner.current) setMax(Math.max(0, inner.current.offsetHeight - box.current.clientHeight));
  }, [job]);

  const [soft, move] = useSoft(!!job && !job.gone);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'back' || (key === 'select' && soft === 'right')) return go({ name: 'menu' });
    if (key === 'select' && job) {
      if (job.invite) return go({ name: 'dial' });
      return report({ type: 'gps' });
    }
    if (key === 'down') setScroll((s) => Math.min(max, s + LINE));
    if (key === 'up') setScroll((s) => Math.max(0, s - LINE));
  });

  if (!job) {
    return (
      <>
        <Header left={t('ui_job')} />
        <div className="empty">{t('ui_no_job')}</div>
        <Softkeys right={t('ui_back')} picked="right" />
      </>
    );
  }

  return (
    <>
      <Header left={job.title} right={job.gone ? t('ui_over') : mmss(left)} />
      <div className="text-box" ref={box}>
        <div className="job" ref={inner} style={{ transform: `translateY(${-scroll}px)` }}>
          <div className="job-stop">{job.from} - {t('ui_stop', job.stop)}</div>
          <div>{job.step}</div>
          <div className="job-place">{job.place}</div>
          {job.code && <div className="job-mark">{t('ui_code', job.code)}</div>}
          {job.note && <div className="job-mark">{job.note}</div>}
          {job.tell && <div>{t('ui_tell', job.tell)}</div>}
          {job.half && <div className="job-mark">{t('ui_code', job.half)}</div>}
          {job.role && <div>{job.role}{job.partner ? ` - ${job.partner}` : ''}</div>}
          {job.invite && <div className="job-mark">{t('ui_need_partner')}</div>}
          {job.condition && <div className="job-stop">{t('ui_bonus', job.condition)}</div>}
          {job.tail && <div className="job-mark">{t('ui_tail')}</div>}
        </div>
      </div>
      <Softkeys left={job.gone ? '' : job.invite ? t('ui_invite') : t('ui_gps')} right={t('ui_back')} picked={soft} />
    </>
  );
};

export default Job;
