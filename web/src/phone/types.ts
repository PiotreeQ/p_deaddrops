export type Theme = 'classic' | 'ice' | 'amber' | 'color';

export type Key = 'up' | 'down' | 'left' | 'right' | 'select' | 'back';

export interface Message {
  id: number;
  from: string;
  time: string;
  title: string;
  body: string;
  read: boolean;
  offer?: number; // set while the offer can still be answered
  done?: boolean;  // about a job that is over: "delete finished jobs" takes it
}

export interface Job {
  title: string;
  from: string;      // the contact
  step: string;
  place: string;
  left: number;      // seconds
  stop: number;      // 1 or 2
  code?: string;     // the padlock code while it is still locked
  tell?: string;     // duo: the code of the partner's box, to read out to them
  half?: string;     // duo: your half of the drop's code
  note?: string;     // duo: what to do with the partner right now
  condition?: string;
  role?: string;     // duo jobs: runner or lookout
  partner?: string;  // duo jobs: the other one's number
  invite?: boolean;  // duo job without a partner yet
  tail?: boolean;
  gone?: boolean;    // evidence: the job is over
}

export interface Contact {
  id: string;
  name: string;
  level: number;
  points: number;
  next?: number;
  done: number;
}

export interface Reputation {
  level: number;
  points: number;
  done: number;
  contacts: Contact[];
}

export interface PhoneData {
  clock: string;
  messages: Message[];
  unread: number;
  job: Job | false;
  reputation?: Reputation;
  number?: string;
  evidence?: boolean;
}

export interface OpenData extends PhoneData {
  theme: Theme;
  locale: Record<string, string>;
}

export type View =
  | { name: 'home' }
  | { name: 'menu' }
  | { name: 'inbox' }
  | { name: 'message'; id: number }
  | { name: 'options'; id: number }
  | { name: 'job' }
  | { name: 'dial' }
  | { name: 'snake' }
  | { name: 'contacts' }
  | { name: 'contact'; id: string }
  | { name: 'number' }
  | { name: 'destroy' };
