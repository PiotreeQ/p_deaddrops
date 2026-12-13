import { useEffect, useRef, useState } from 'react';
import { t } from '@/lib/locale';
import { Header, KeySignal, Softkeys, useKey } from '../parts';
import { Key, View } from '../types';

interface Props {
  signal: KeySignal | null;
  go: (view: View) => void;
}

const COLS = 28;
const ROWS = 16;
const CELL = 12;

type Point = [number, number];
type State = 'ready' | 'playing' | 'paused' | 'over';

const DIRS: Partial<Record<Key, Point>> = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };

// the best score lives in the page's storage, which may not be there
const loadBest = () => {
  try {
    return Number(localStorage.getItem('snake_best')) || 0;
  } catch {
    return 0;
  }
};
const saveBest = (score: number) => {
  try {
    localStorage.setItem('snake_best', String(score));
  } catch {
    // nothing to keep it in
  }
};

const freeCell = (snake: Point[]): Point => {
  for (;;) {
    const p: Point = [Math.floor(Math.random() * COLS), Math.floor(Math.random() * ROWS)];
    if (!snake.some(([x, y]) => x === p[0] && y === p[1])) return p;
  }
};

const startSnake = (): Point[] => [[6, 8], [5, 8], [4, 8], [3, 8]];

const Snake = ({ signal, go }: Props) => {
  // the game runs on refs, the state only redraws it
  const body = useRef<Point[]>(startSnake());
  const food = useRef<Point>(freeCell(body.current));
  const dir = useRef<Point>([1, 0]);
  const turn = useRef<Point | null>(null);
  const [, redraw] = useState(0);
  const [state, setState] = useState<State>('ready');
  const [score, setScore] = useState(0);
  const [best, setBest] = useState(loadBest);

  const restart = () => {
    body.current = startSnake();
    food.current = freeCell(body.current);
    dir.current = [1, 0];
    turn.current = null;
    setScore(0);
    setState('playing');
  };

  useKey(signal, (key) => {
    if (key === 'back') return go({ name: 'menu' });
    if (key === 'select') {
      if (state === 'playing') setState('paused');
      else if (state === 'paused') setState('playing');
      else restart();
      return;
    }
    const d = DIRS[key];
    if (!d) return;
    if (state === 'ready' || state === 'over') return restart();
    // no turning back into its own neck
    if (d[0] !== -dir.current[0] || d[1] !== -dir.current[1]) turn.current = d;
  });

  useEffect(() => {
    if (state !== 'playing') return;
    // a little faster with every 5 bites
    const speed = Math.max(70, 150 - Math.floor(score / 50) * 10);
    const timer = setInterval(() => {
      if (turn.current) {
        dir.current = turn.current;
        turn.current = null;
      }
      const snake = body.current;
      const head = snake[0];
      // the edges wrap around, like Snake II on the 3310
      const next: Point = [(head[0] + dir.current[0] + COLS) % COLS, (head[1] + dir.current[1] + ROWS) % ROWS];
      if (snake.some(([x, y], i) => i < snake.length - 1 && x === next[0] && y === next[1])) {
        setState('over');
        return;
      }
      if (next[0] === food.current[0] && next[1] === food.current[1]) {
        body.current = [next, ...snake];
        food.current = freeCell(body.current);
        const value = score + 10;
        setScore(value);
        if (value > best) {
          setBest(value);
          saveBest(value);
        }
      } else {
        body.current = [next, ...snake.slice(0, -1)];
      }
      redraw((n) => n + 1);
    }, speed);
    return () => clearInterval(timer);
  }, [state, score, best]);

  return (
    <>
      <Header left={t('ui_snake')} right={String(score).padStart(4, '0')} />
      <div className="snake" style={{ width: COLS * CELL, height: ROWS * CELL }}>
        {body.current.map(([x, y], i) => (
          <i key={i} style={{ left: x * CELL, top: y * CELL }} />
        ))}
        <b style={{ left: food.current[0] * CELL, top: food.current[1] * CELL }} />
        {state !== 'playing' && (
          <div className="snake-note">
            {state === 'over' && <div>{t('ui_game_over')}</div>}
            {state === 'paused' && <div>{t('ui_paused')}</div>}
            <div>{t('ui_best', best)}</div>
          </div>
        )}
      </div>
      <Softkeys left={state === 'playing' ? t('ui_pause') : t('ui_play')} right={t('ui_back')} />
    </>
  );
};

export default Snake;
