import { useEffect, useRef, useState } from 'react';
import { t } from '@/lib/locale';
import { Header, KeySignal, Softkeys, useKey, useSoft } from '../parts';
import { PhoneData, View } from '../types';

interface Props {
  data: PhoneData;
  id: number;
  signal: KeySignal | null;
  go: (view: View) => void;
}

const LINE = 26; // px moved by one press of up or down

const Message = ({ data, id, signal, go }: Props) => {
  const message = data.messages.find((m) => m.id === id);
  const box = useRef<HTMLDivElement>(null);
  const text = useRef<HTMLParagraphElement>(null);
  const [scroll, setScroll] = useState(0);
  const [max, setMax] = useState(0);

  useEffect(() => {
    if (box.current && text.current) setMax(Math.max(0, text.current.offsetHeight - box.current.clientHeight));
  }, [message?.body]);

  // an officer reading a seized burner can't change it
  const options = !!message && !data.evidence;
  const [soft, move] = useSoft(options);

  useKey(signal, (key) => {
    if (move(key)) return;
    if (key === 'back' || (key === 'select' && soft === 'right')) go({ name: 'inbox' });
    else if (key === 'select' && options) go({ name: 'options', id });
    else if (key === 'down') setScroll((s) => Math.min(max, s + LINE));
    else if (key === 'up') setScroll((s) => Math.max(0, s - LINE));
  });

  if (!message) return null;
  return (
    <>
      <Header left={message.from} right={message.time} />
      <div className="text-box" ref={box}>
        <p className="text" ref={text} style={{ transform: `translateY(${-scroll}px)` }}>{message.body}</p>
      </div>
      <Softkeys left={options ? t('ui_options') : ''} right={t('ui_back')} picked={soft} />
    </>
  );
};

export default Message;
