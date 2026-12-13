import { ReactNode, useEffect, useRef, useState } from 'react';
import { Key } from './types';

export interface KeySignal {
  key: Key;
  n: number; // goes up with every press, so the same key twice is two presses
}

/** Runs `handler` once for every key press that reaches the phone */
export const useKey = (signal: KeySignal | null, handler: (key: Key) => void) => {
  const last = useRef(signal?.n ?? 0);
  const saved = useRef(handler);
  saved.current = handler;

  useEffect(() => {
    if (!signal || signal.n === last.current) return;
    last.current = signal.n;
    saved.current(signal.key);
  }, [signal]);
};

/** Signal bars and battery, like the real thing */
export const StatusBar = () => (
  <div className="status">
    <div className="bars">
      {[0, 1, 2, 3].map((i) => <i key={i} style={{ height: 6 + i * 4 }} />)}
    </div>
    <div className="battery">
      <div className="cells"><i /><i /><i /></div>
      <b />
    </div>
  </div>
);

export const Header = ({ left, right }: { left: ReactNode; right?: ReactNode }) => (
  <div className="header">
    <span>{left}</span>
    <span>{right}</span>
  </div>
);

export type Soft = 'left' | 'right';

/**
 * Which of the two labels at the bottom is picked. Left and right arrows move between them
 * (when both are there), Enter does the picked one. Starts on the left one if there is one
 */
export const useSoft = (hasLeft: boolean, hasRight = true) => {
  const [soft, setSoft] = useState<Soft>(hasLeft ? 'left' : 'right');
  const current: Soft = soft === 'left' && !hasLeft ? 'right' : soft === 'right' && !hasRight ? 'left' : soft;
  /** true when the key was a left / right arrow and was used */
  const move = (key: Key) => {
    if (key === 'left' && hasLeft) { setSoft('left'); return true; }
    if (key === 'right' && hasRight) { setSoft('right'); return true; }
    return key === 'left' || key === 'right';
  };
  return [current, move] as const;
};

/** The two labels at the bottom of the screen; the picked one is highlighted */
export const Softkeys = ({ left, right, picked }: { left?: string; right?: string; picked?: Soft }) => (
  <div className="softkeys">
    <span className={picked === 'left' && left ? 'soft picked' : 'soft'}>{left}</span>
    <span className={picked === 'right' && right ? 'soft picked' : 'soft'}>{right}</span>
  </div>
);

interface ListItem {
  key: string | number;
  title: ReactNode;
  sub?: ReactNode;
  side?: ReactNode;
  mark?: boolean;
  icon?: string; // a small colored square, early color theme only
}

/** A list with one row picked. Only `rows` rows fit, the window follows the picked one */
export const List = ({ items, selected, rows }: { items: ListItem[]; selected: number; rows: number }) => {
  const start = Math.min(Math.max(0, selected - rows + 1), Math.max(0, items.length - rows));
  return (
    <div className="list">
      {items.slice(start, start + rows).map((item, i) => (
        <div key={item.key} className={start + i === selected ? 'row picked' : 'row'}>
          <div className="row-top">
            <span className="row-title">
              {item.icon && <i className="icon" style={{ background: item.icon }} />}
              {item.mark && <i className="dot" />}
              {item.title}
            </span>
            {item.side && <span>{item.side}</span>}
          </div>
          {item.sub && <div className="row-sub">{item.sub}</div>}
        </div>
      ))}
    </div>
  );
};

/** Moves a pick up or down, wrapping around like an old phone menu */
export const step = (index: number, count: number, key: Key) => {
  if (count === 0) return 0;
  if (key === 'up') return (index - 1 + count) % count;
  if (key === 'down') return (index + 1) % count;
  return index;
};

export const mmss = (seconds: number) => {
  const s = Math.max(0, Math.floor(seconds));
  return `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
};
