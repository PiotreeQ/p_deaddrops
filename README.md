# FiveM React + shadcn + Lua boilerplate

The pScripts resource layout (the same as p_billing): `config/`, `modules/<name>/client.lua | server.lua`, `locales/`, `web/` (React 18, Vite, Tailwind 4, shadcn components on Radix, lucide icons). Uses `ox_lib`, `oxmysql` and `p_bridge`.

```
config/main.lua         language from p_bridge, Config.Debug, command and key
locales/en.json, pl.json  every text, in Lua with locale('key'), in the UI with t('key')
modules/ui/client.lua   opens and closes the panel, NUI callbacks to the server
modules/core/server.lua server checks: rate limit, text cleaning, the example callback
web/src/components/ui   shadcn components: button, input, textarea, label, select, tabs, dialog, checkbox, badge
web/src/components/App.tsx  example panel
```

## UI

```
cd web
pnpm install
pnpm start        # in the browser, with the debugData mock
pnpm build        # into web/build, which the resource loads
pnpm start:game   # rebuilds on every save
```

`web/build` is not in git: build before starting the resource or packing a release.

## Rules this template follows

- Flat look: no shadows, gradients or glow.
- No pure white (#ffffff): it glows in game. Text is #e4e4e7.
- No "·" as a separator in the UI.
- The UI is sized in rem by the resolution (`index.css`), so it scales from 1080p to 4K.
- Everything a client sends is checked on the server.

## New resource from this template

1. GitHub: Use this template.
2. Rename the folder to the resource name. Event and callback names use `cache.resource`, nothing else to rename.
3. Change `description` in `fxmanifest.lua` and `<title>` in `web/index.html`.
