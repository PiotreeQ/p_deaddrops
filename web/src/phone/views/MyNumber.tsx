import { t } from '@/lib/locale';
import { Header, KeySignal, Softkeys, useKey } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  signal: KeySignal | null;
  go: (view: View) => void;
}

/** This burner's number: give it to a partner for a duo job */
const MyNumber = ({ data, signal, go }: Props) => {
  useKey(signal, (key) => {
    if (key === 'back' || key === 'select') go({ name: 'menu' });
  });

  return (
    <>
      <Header left={t('ui_my_number')} />
      <div className="number">555-{data.number ?? '----'}</div>
      <p className="text small center">{t('ui_number_text')}</p>
      <Softkeys right={t('ui_back')} picked="right" />
    </>
  );
};

export default MyNumber;
