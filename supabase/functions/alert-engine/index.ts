// Deploy as a Supabase Edge Function named alert-engine.
// Required server-side secrets: MARKET_DATA_BASE_URL, MARKET_DATA_API_KEY,
// FIREBASE_PROJECT_ID and FIREBASE_SERVICE_ACCOUNT_JSON.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type' };

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  const auth = req.headers.get('authorization');
  if (auth !== `Bearer ${Deno.env.get('CRON_SECRET')}`) return new Response('Unauthorized', { status: 401, headers: cors });

  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const { data: rules, error } = await db.from('alert_rules').select('id,user_id,instrument_id,rule_type,target_price,last_triggered_at,cooldown_minutes,instruments(symbol,exchange,company_name)').eq('is_active', true);
  if (error) return Response.json({ error: error.message }, { status: 500, headers: cors });

  // Replace this adapter with your licensed provider's REST client. Never call a market feed from the browser.
  async function quote(symbol: string, exchange: string): Promise<number | null> {
    const endpoint = new URL(Deno.env.get('MARKET_DATA_BASE_URL')!);
    endpoint.searchParams.set('symbol', symbol);
    endpoint.searchParams.set('exchange', exchange);
    const r = await fetch(endpoint, { headers: { Authorization: `Bearer ${Deno.env.get('MARKET_DATA_API_KEY')}` } });
    if (!r.ok) return null;
    const payload = await r.json();
    return Number(payload.price ?? payload.last ?? NaN) || null;
  }

  const triggered: string[] = [];
  for (const rule of rules ?? []) {
    const instrument = Array.isArray(rule.instruments) ? rule.instruments[0] : rule.instruments;
    if (!instrument) continue;
    const price = await quote(instrument.symbol, instrument.exchange);
    if (price === null) continue;
    const meets = (rule.rule_type === 'entry_below' || rule.rule_type === 'price_below') ? price <= rule.target_price : price >= rule.target_price;
    const last = rule.last_triggered_at ? new Date(rule.last_triggered_at).getTime() : 0;
    if (!meets || (Date.now() - last) < rule.cooldown_minutes * 60_000) continue;
    await db.from('alert_events').insert({ alert_rule_id: rule.id, observed_price: price, payload: { symbol: instrument.symbol, price, rule_type: rule.rule_type } });
    await db.from('alert_rules').update({ last_triggered_at: new Date().toISOString() }).eq('id', rule.id);
    // Send FCM here through Firebase Admin HTTP v1 with a service-account token.
    triggered.push(rule.id);
  }
  return Response.json({ checked: rules?.length ?? 0, triggered }, { headers: cors });
});

