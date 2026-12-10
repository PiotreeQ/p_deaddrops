// Texts come from the resource's locales/*.json (sent with 'open'): t('ui_title'), t('ui_sent', value)
let texts: Record<string, string> = {};

export const setLocale = (map: Record<string, string> | undefined) => { texts = map ?? {}; };

export const t = (key: string, ...args: (string | number)[]) => {
    let i = 0;
    return (texts[key] ?? key).replace(/%s/g, () => String(args[i++] ?? ''));
};
