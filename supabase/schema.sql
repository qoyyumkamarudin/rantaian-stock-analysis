-- Rantaian production schema. Run in Supabase SQL Editor as a single script.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  language text not null default 'en' check (language in ('en', 'ms')),
  theme text not null default 'dark' check (theme in ('light', 'dark')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.instruments (
  id uuid primary key default gen_random_uuid(),
  symbol text not null,
  exchange text not null check (exchange in ('BURSA', 'US')),
  company_name text not null,
  currency text not null,
  shariah_status text not null default 'pending' check (shariah_status in ('verified', 'pending', 'not_compliant')),
  shariah_source text,
  shariah_verified_at timestamptz,
  logo_url text,
  created_at timestamptz not null default now(),
  unique(symbol, exchange)
);

create table if not exists public.watchlists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null default 'My Watchlist',
  is_weekly_ai_list boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.watchlist_items (
  watchlist_id uuid not null references public.watchlists(id) on delete cascade,
  instrument_id uuid not null references public.instruments(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (watchlist_id, instrument_id)
);

create table if not exists public.alert_rules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  instrument_id uuid not null references public.instruments(id) on delete cascade,
  rule_type text not null check (rule_type in ('entry_below', 'take_profit_above', 'price_above', 'price_below')),
  target_price numeric(18,6) not null check (target_price > 0),
  is_active boolean not null default true,
  cooldown_minutes integer not null default 1440 check (cooldown_minutes >= 0),
  last_triggered_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.alert_events (
  id uuid primary key default gen_random_uuid(),
  alert_rule_id uuid not null references public.alert_rules(id) on delete cascade,
  observed_price numeric(18,6) not null,
  payload jsonb not null default '{}'::jsonb,
  delivered_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  provider text not null default 'fcm',
  registration_id text not null unique,
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create table if not exists public.ai_conversations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text,
  created_at timestamptz not null default now()
);

create table if not exists public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.ai_conversations(id) on delete cascade,
  role text not null check (role in ('user', 'assistant')),
  content text not null,
  citations jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.watchlists enable row level security;
alter table public.watchlist_items enable row level security;
alter table public.alert_rules enable row level security;
alter table public.alert_events enable row level security;
alter table public.push_devices enable row level security;
alter table public.ai_conversations enable row level security;
alter table public.ai_messages enable row level security;
alter table public.instruments enable row level security;

create policy "users manage own profile" on public.profiles for all using (auth.uid() = id) with check (auth.uid() = id);
create policy "authenticated users read screened instruments" on public.instruments for select to authenticated using (shariah_status = 'verified');
create policy "users manage own watchlists" on public.watchlists for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "users manage own watchlist items" on public.watchlist_items for all using (exists (select 1 from public.watchlists w where w.id = watchlist_id and w.user_id = auth.uid())) with check (exists (select 1 from public.watchlists w where w.id = watchlist_id and w.user_id = auth.uid()));
create policy "users manage own alerts" on public.alert_rules for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "users read own alert events" on public.alert_events for select using (exists (select 1 from public.alert_rules r where r.id = alert_rule_id and r.user_id = auth.uid()));
create policy "users manage own devices" on public.push_devices for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "users manage own conversations" on public.ai_conversations for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "users manage own messages" on public.ai_messages for all using (exists (select 1 from public.ai_conversations c where c.id = conversation_id and c.user_id = auth.uid())) with check (exists (select 1 from public.ai_conversations c where c.id = conversation_id and c.user_id = auth.uid()));

create or replace function public.create_profile_for_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name) values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1)));
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.create_profile_for_user();

