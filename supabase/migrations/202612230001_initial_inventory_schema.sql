-- Inventory Management System - Supabase initial schema
-- Apply in Supabase SQL Editor. Designed for multi-branch stock and ironing workflow.

create extension if not exists pgcrypto;

create table if not exists public.branches (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.colors (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  product_code text unique,
  name text not null,
  color_id uuid references public.colors(id) on delete restrict,
  size text not null default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists products_variant_unique
  on public.products (lower(name), coalesce(color_id::text, ''), lower(size));

create table if not exists public.stock_batches (
  id uuid primary key default gen_random_uuid(),
  movement_type text not null check (movement_type in (
    'receipt', 'adjustment_in', 'adjustment_out',
    'ironing_send', 'ironing_receive', 'branch_transfer'
  )),
  reference_no text,
  note text,
  occurred_at timestamptz not null default now(),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  batch_id uuid not null references public.stock_batches(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete restrict,
  quantity integer not null check (quantity > 0),
  from_branch_id uuid references public.branches(id) on delete restrict,
  to_branch_id uuid references public.branches(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint stock_movement_branch_check check (
    (from_branch_id is null and to_branch_id is not null) or
    (from_branch_id is not null and to_branch_id is null) or
    (from_branch_id is not null and to_branch_id is not null)
  )
);

create index if not exists stock_movements_product_idx on public.stock_movements(product_id);
create index if not exists stock_movements_batch_idx on public.stock_movements(batch_id);
create index if not exists stock_batches_occurred_idx on public.stock_batches(occurred_at desc);

-- Current on-hand quantity by product and branch.
create or replace view public.stock_balances as
select
  p.id as product_id,
  p.name as product_name,
  p.product_code,
  p.size,
  p.color_id,
  c.name as color_name,
  b.id as branch_id,
  b.name as branch_name,
  coalesce(sum(
    case
      when sb.movement_type in ('receipt', 'adjustment_in', 'ironing_receive')
           and sm.to_branch_id = b.id then sm.quantity
      when sb.movement_type in ('adjustment_out', 'ironing_send')
           and sm.from_branch_id = b.id then -sm.quantity
      when sb.movement_type = 'branch_transfer' and sm.to_branch_id = b.id then sm.quantity
      when sb.movement_type = 'branch_transfer' and sm.from_branch_id = b.id then -sm.quantity
      else 0
    end
  ), 0)::bigint as quantity
from public.products p
cross join public.branches b
left join public.colors c on c.id = p.color_id
left join public.stock_movements sm on sm.product_id = p.id
left join public.stock_batches sb on sb.id = sm.batch_id
where p.is_active and b.is_active
group by p.id, p.name, p.product_code, p.size, p.color_id, c.name, b.id, b.name;

-- Quantity currently away for ironing, tracked by product and source/destination branches.
create or replace view public.ironing_balances as
select
  sm.product_id,
  p.name as product_name,
  p.size,
  c.name as color_name,
  sm.from_branch_id as sending_branch_id,
  fb.name as sending_branch_name,
  sm.to_branch_id as receiving_branch_id,
  tb.name as receiving_branch_name,
  sum(case when sb.movement_type = 'ironing_send' then sm.quantity
           when sb.movement_type = 'ironing_receive' then -sm.quantity
           else 0 end)::bigint as quantity
from public.stock_movements sm
join public.stock_batches sb on sb.id = sm.batch_id
join public.products p on p.id = sm.product_id
left join public.colors c on c.id = p.color_id
left join public.branches fb on fb.id = sm.from_branch_id
left join public.branches tb on tb.id = sm.to_branch_id
where sb.movement_type in ('ironing_send', 'ironing_receive')
group by sm.product_id, p.name, p.size, c.name, sm.from_branch_id, fb.name, sm.to_branch_id, tb.name
having sum(case when sb.movement_type = 'ironing_send' then sm.quantity
                when sb.movement_type = 'ironing_receive' then -sm.quantity
                else 0 end) <> 0;

-- Keep updated_at current when a product is edited.
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists products_set_updated_at on public.products;
create trigger products_set_updated_at
before update on public.products
for each row execute function public.set_updated_at();

-- Seed the three branches present in the supplied workbook.
insert into public.branches (name) values
  ('ยะลา'), ('นราธิวาส'), ('ปัตตานี')
on conflict (name) do nothing;

-- Enable RLS on all base tables.
alter table public.branches enable row level security;
alter table public.colors enable row level security;
alter table public.products enable row level security;
alter table public.stock_batches enable row level security;
alter table public.stock_movements enable row level security;

-- Authenticated staff can read active master data; authenticated users can manage it.
drop policy if exists "branches_read_authenticated" on public.branches;
create policy "branches_read_authenticated" on public.branches
for select to authenticated using (true);
drop policy if exists "branches_manage_authenticated" on public.branches;
create policy "branches_manage_authenticated" on public.branches
for all to authenticated using (true) with check (true);

drop policy if exists "colors_read_authenticated" on public.colors;
create policy "colors_read_authenticated" on public.colors
for select to authenticated using (true);
drop policy if exists "colors_manage_authenticated" on public.colors;
create policy "colors_manage_authenticated" on public.colors
for all to authenticated using (true) with check (true);

drop policy if exists "products_read_authenticated" on public.products;
create policy "products_read_authenticated" on public.products
for select to authenticated using (true);
drop policy if exists "products_manage_authenticated" on public.products;
create policy "products_manage_authenticated" on public.products
for all to authenticated using (true) with check (true);

drop policy if exists "batches_read_authenticated" on public.stock_batches;
create policy "batches_read_authenticated" on public.stock_batches
for select to authenticated using (true);
drop policy if exists "batches_manage_authenticated" on public.stock_batches;
create policy "batches_manage_authenticated" on public.stock_batches
for all to authenticated using (true) with check (true);

drop policy if exists "movements_read_authenticated" on public.stock_movements;
create policy "movements_read_authenticated" on public.stock_movements
for select to authenticated using (true);
drop policy if exists "movements_manage_authenticated" on public.stock_movements;
create policy "movements_manage_authenticated" on public.stock_movements
for all to authenticated using (true) with check (true);

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.branches, public.colors, public.products,
  public.stock_batches, public.stock_movements to authenticated;
grant select on public.stock_balances, public.ironing_balances to authenticated;
