import { MutableRefObject, useEffect, useRef } from 'react';
import { noop } from '../utils/misc';

interface NuiMessageData<T = unknown> {
  action: string;
  data: T;
}

type NuiHandlerSignature<T> = (data: T) => void;

/**
 * Listens for one `action` sent from Lua. Works for NUI (objects) and DUI (JSON strings) alike.
 *
 * @example
 * useNuiEvent<{ clock: string }>('clock', (data) => setClock(data.clock))
 */
export const useNuiEvent = <T = unknown>(action: string, handler: (data: T) => void) => {
  const savedHandler: MutableRefObject<NuiHandlerSignature<T>> = useRef(noop);

  useEffect(() => {
    savedHandler.current = handler;
  }, [handler]);

  useEffect(() => {
    const eventListener = (event: MessageEvent<NuiMessageData<T> | string>) => {
      let message = event.data;
      if (typeof message === 'string') {
        try {
          message = JSON.parse(message) as NuiMessageData<T>;
        } catch {
          return;
        }
      }
      if (message && message.action === action) savedHandler.current(message.data);
    };

    window.addEventListener('message', eventListener);
    return () => window.removeEventListener('message', eventListener);
  }, [action]);
};
