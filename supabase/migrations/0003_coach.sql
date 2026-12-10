-- Quota quotidien de questions au coach IA, par utilisateur.
-- Chaque question coûte un appel à l'API Claude : la limite protège la facture.

create table public.coach_usage (
  user_id uuid not null references auth.users on delete cascade,
  day     date not null default (now() at time zone 'Europe/Paris')::date,
  count   int  not null default 0,
  primary key (user_id, day)
);

-- Pas de policy : la table n'est lisible et modifiable que par la fonction ci-dessous.
alter table public.coach_usage enable row level security;

-- Réserve une question pour l'utilisateur connecté. Renvoie le nombre de
-- questions restantes aujourd'hui, ou -1 si la limite est atteinte.
create or replace function public.coach_take_quota(p_limit int)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  today date := (now() at time zone 'Europe/Paris')::date;
  used int;
begin
  if uid is null then
    raise exception 'Connexion requise';
  end if;
  insert into public.coach_usage (user_id, day, count)
  values (uid, today, 1)
  on conflict (user_id, day) do update
    set count = public.coach_usage.count + 1
    where public.coach_usage.count < p_limit
  returning count into used;
  if used is null then
    return -1;
  end if;
  return p_limit - used;
end;
$$;

revoke all on function public.coach_take_quota(int) from public, anon;
grant execute on function public.coach_take_quota(int) to authenticated;
