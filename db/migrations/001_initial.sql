-- Migration: 001_initial
-- Created: 2026-05-17
-- Purpose: Initial schema for congress-trades signal platform

-- Members of Congress
create table members (
  id uuid primary key default gen_random_uuid(),
  bioguide_id text unique not null,
  full_name text not null,
  chamber text check (chamber in ('house','senate')),
  party text,
  state text,
  district text,
  active boolean default true,
  created_at timestamptz default now()
);

-- Committees
create table committees (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  chamber text,
  sector_tags text[]
);

create table committee_memberships (
  member_id uuid references members(id) on delete cascade,
  committee_id uuid references committees(id) on delete cascade,
  role text,
  primary key (member_id, committee_id)
);

-- Raw filings
create table disclosures (
  id uuid primary key default gen_random_uuid(),
  member_id uuid references members(id),
  filing_url text unique not null,
  filing_date date not null,
  source text check (source in ('house_clerk','senate_efd')),
  raw_payload jsonb,
  parsed_at timestamptz,
  created_at timestamptz default now()
);

-- Individual transactions
create table trades (
  id uuid primary key default gen_random_uuid(),
  disclosure_id uuid references disclosures(id) on delete cascade,
  member_id uuid references members(id),
  ticker text,
  asset_name text,
  asset_type text check (asset_type in ('stock','option_call','option_put','bond','etf','other')),
  transaction_type text check (transaction_type in ('purchase','sale','exchange','sale_partial')),
  transaction_date date not null,
  disclosure_date date not null,
  reporting_lag_days int generated always as (disclosure_date - transaction_date) stored,
  amount_min numeric,
  amount_max numeric,
  owner text,
  created_at timestamptz default now()
);
create index idx_trades_ticker_date on trades(ticker, transaction_date desc);
create index idx_trades_member_date on trades(member_id, transaction_date desc);

-- Signal scoring
create table signals (
  id uuid primary key default gen_random_uuid(),
  trade_id uuid references trades(id) on delete cascade unique,
  score int check (score between 0 and 100),
  committee_match boolean,
  is_cluster boolean,
  cluster_size int,
  is_options boolean,
  member_hit_rate numeric,
  geopolitical_tags text[],
  rationale text,
  scored_at timestamptz default now()
);
create index idx_signals_score on signals(score desc);

-- Users (productize-later, but build it in now)
create table users (
  id uuid primary key default gen_random_uuid(),
  email text unique not null,
  tier text default 'free' check (tier in ('free','pro','founder')),
  created_at timestamptz default now()
);

create table watchlists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references users(id) on delete cascade,
  name text,
  member_ids uuid[],
  tickers text[],
  min_score int default 70,
  alerts_enabled boolean default true
);

-- Execution tracking
create table executions (
  id uuid primary key default gen_random_uuid(),
  signal_id uuid references signals(id),
  mode text check (mode in ('paper','live')),
  alpaca_order_id text,
  ticker text,
  side text,
  qty numeric,
  filled_avg_price numeric,
  status text,
  pnl numeric,
  opened_at timestamptz,
  closed_at timestamptz
);
