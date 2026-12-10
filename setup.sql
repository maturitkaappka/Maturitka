-- Maturitka: spusť celé v Supabase → SQL Editor → New query → Run

-- 1) Tabulky
create table public.classes (
  code text primary key,
  name text
);
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  email text not null,
  nickname text not null check (char_length(nickname) between 2 and 20),
  grade text not null,
  subjects text[] not null default '{}',
  class_code text not null references public.classes(code),
  created_at timestamptz default now()
);
create table public.scores (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  coins int not null default 0 check (coins >= 0),
  gems int not null default 0 check (gems >= 0),
  days int not null default 0,
  tests int not null default 0,
  runs int not null default 0,
  state jsonb,
  updated_at timestamptz default now()
);

-- 2) Zabezpečení (každý vidí a mění jen svoje řádky)
alter table public.classes enable row level security;   -- bez pravidel: kódy nejdou vylistovat
alter table public.profiles enable row level security;
alter table public.scores enable row level security;

create policy "profil: čtení vlastního" on public.profiles for select using (id = auth.uid());
create policy "profil: vložení vlastního" on public.profiles for insert with check (id = auth.uid());
create policy "profil: úprava vlastního" on public.profiles for update using (id = auth.uid()) with check (id = auth.uid());

create policy "skóre: čtení vlastního" on public.scores for select using (user_id = auth.uid());
create policy "skóre: vložení vlastního" on public.scores for insert with check (user_id = auth.uid());
create policy "skóre: úprava vlastního" on public.scores for update using (user_id = auth.uid()) with check (user_id = auth.uid());

-- 3) Jen školní e-maily
create or replace function public.only_school_email() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if lower(new.email) not like '%@svzskladno.cz' then
    raise exception 'Povolen je jen školní e-mail';
  end if;
  return new;
end $$;
create trigger only_school_email before insert on auth.users
  for each row execute function public.only_school_email();

-- 4) Žebříček: vrací jen přezdívky a body spolužáků ze STEJNÉ třídy (žádné e-maily)
create or replace function public.leaderboard()
returns table (nickname text, coins int, gems int, days int, tests int, runs int, score int, is_me boolean)
language sql security definer set search_path = public stable as $$
  select p.nickname, s.coins, s.gems, s.days, s.tests, s.runs, s.coins + 10 * s.gems, p.id = auth.uid()
  from public.profiles p
  join public.scores s on s.user_id = p.id
  where p.class_code = (select class_code from public.profiles where id = auth.uid())
  order by 7 desc
  limit 100;
$$;
revoke all on function public.leaderboard() from public, anon;
grant execute on function public.leaderboard() to authenticated;

-- 5) Kódy tříd (uprav / přidej další řádky)
insert into public.classes (code, name) values
  ('4L-2027', '4. ročník Zdravotnické lyceum'),
  ('3L-2028', '3. ročník Zdravotnické lyceum');
