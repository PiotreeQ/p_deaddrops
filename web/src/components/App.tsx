import { useEffect, useState } from 'react';
import { Send, X } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Input, Label } from '@/components/ui/input';
import { Badge } from '@/components/ui/badge';
import { useNuiEvent } from '@/hooks/useNuiEvent';
import { fetchNui } from '@/utils/fetchNui';
import { debugData } from '@/utils/debugData';
import { isEnvBrowser } from '@/utils/misc';
import { setLocale, t } from '@/lib/locale';

interface OpenData {
    locale: Record<string, string>;
    name: string;
}

// browser preview (pnpm start)
debugData<OpenData>([{
    action: 'open',
    data: {
        name: 'John Doe',
        locale: { ui_title: 'Panel', ui_subtitle: 'React + shadcn in FiveM', ui_close: 'Close', ui_name: 'Name', ui_name_placeholder: 'Type something', ui_send: 'Send to the server', ui_sent: 'The server answered: %s' },
    },
}]);

const App: React.FC = () => {
    const [data, setData] = useState<OpenData | null>(null);
    const [value, setValue] = useState('');
    const [answer, setAnswer] = useState<{ ok: boolean; text: string } | null>(null);

    useNuiEvent<OpenData>('open', (d) => {
        setLocale(d.locale);
        setAnswer(null);
        setData(d);
    });
    useNuiEvent('close', () => setData(null));

    const close = () => {
        if (isEnvBrowser()) setData(null);
        else fetchNui('close');
    };

    useEffect(() => {
        const onKey = (e: KeyboardEvent) => { if (e.code === 'Escape' && data) close(); };
        window.addEventListener('keydown', onKey);
        return () => window.removeEventListener('keydown', onKey);
    }, [data]);

    const send = async () => {
        const res = await fetchNui<{ ok?: boolean; value?: string; error?: string }>('send', { value }, { ok: true, value: value.toUpperCase() });
        setAnswer(res?.ok ? { ok: true, text: t('ui_sent', res.value ?? '') } : { ok: false, text: res?.error ?? '' });
    };

    if (!data) return null;
    return (
        <div className="absolute inset-0 flex items-center justify-center">
            <div className="flex w-[28rem] flex-col rounded-xl border bg-card text-card-foreground">
                <div className="flex items-center justify-between border-b px-5 py-3.5">
                    <div>
                        <h1 className="text-base font-semibold">{t('ui_title')}</h1>
                        <p className="text-xs text-muted-foreground">{t('ui_subtitle')}</p>
                    </div>
                    <button aria-label={t('ui_close')} onClick={close} className="rounded-md p-1 text-muted-foreground transition-colors hover:bg-accent hover:text-foreground">
                        <X className="size-4" />
                    </button>
                </div>
                <div className="flex flex-col gap-3 p-5">
                    <Badge variant="gray" className="self-start">{data.name}</Badge>
                    <div className="flex flex-col gap-1.5">
                        <Label htmlFor="value">{t('ui_name')}</Label>
                        <Input id="value" maxLength={32} placeholder={t('ui_name_placeholder')} value={value}
                            onChange={(e) => setValue(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && send()} />
                    </div>
                    {answer && <p className={answer.ok ? 'text-sm text-muted-foreground' : 'text-sm text-destructive'}>{answer.text}</p>}
                </div>
                <div className="flex justify-end gap-2 border-t px-5 py-3">
                    <Button variant="outline" onClick={close}>{t('ui_close')}</Button>
                    <Button onClick={send} disabled={!value.trim()}><Send />{t('ui_send')}</Button>
                </div>
            </div>
        </div>
    );
};

export default App;
