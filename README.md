# Rantaian Stock Analysis System (MVP)

A responsive, dependency-free prototype for a Shariah-focused stock analysis product. Open `index.html` directly, or serve it locally with Node:

```powershell
node -e "require('http').createServer((q,s)=>{let f=q.url=='/'?'index.html':q.url.slice(1);require('fs').readFile(f,(e,d)=>{s.writeHead(e?404:200);s.end(e?'Not found':d)})}).listen(4173)"
```

Then visit `http://localhost:4173`.

## Production integrations required

- Licensed Bursa and US market data (including corporate actions and charts).
- Verified Shariah screening source (e.g. Securities Commission Malaysia list plus a methodology for US securities).
- Backend/database (PostgreSQL or Supabase) for users, watchlists, alert rules, audit records and preferences.
- Secure server-side AI integration, with financial-risk guardrails and source citations.
- Push notification provider (Firebase Cloud Messaging / APNs) and scheduled jobs.
- A hosting account (such as Cloudflare Pages, Netlify, or Vercel) to publish the frontend and backend.

All market figures in this MVP are illustrative—not live prices or investment advice.

## Supabase + Firebase setup

1. Run `supabase/schema.sql` once in the Supabase SQL Editor.
2. Copy `config.example.js` to `config.js`, fill only public browser values, and do not commit secret keys.
3. Store market-data, OpenAI and Firebase service-account credentials exclusively as Supabase Edge Function secrets.
4. Deploy `supabase/functions/alert-engine` and schedule it with Supabase Cron after selecting a licensed market-data provider.
5. Replace the Firebase service-worker placeholder using the Firebase project web configuration before enabling notification permission in the app.

