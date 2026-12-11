-- Mode invité du coach IA : quelques actions par jour sans compte.
-- Chaque action coûte un appel à l'API Claude. Pour protéger la facture, la
-- fonction « coach » compte les actions invitées par appareil ET par adresse
-- IP (empreintes SHA-256, jamais l'adresse en clair), avec en plus un plafond
-- global pour tous les invités réunis.

create table public.coach_guest_usage (
  key   text not null,  -- 'device:<empreinte>', 'ip:<empreinte>' ou 'global'
  day   date not null default (now() at time zone 'Europe/Paris')::date,
  count int  not null default 0,
  primary key (key, day)
);

-- Pas de policy : seule la fonction ci-dessous y touche.
alter table public.coach_guest_usage enable row level security;

-- Réserve une action invitée si aucune des clés n'a atteint p_limit et si le
-- total du jour reste sous p_global. Renvoie les actions restantes pour cet
-- invité, -1 si sa limite est atteinte, -2 si le plafond global l'est.
create or replace function public.coach_take_guest_quota(p_keys text[], p_limit int, p_global int)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Europe/Paris')::date;
  k text;
  used int := 0;
  total int;
begin
  -- Une réservation à la fois : pas de dépassement en cas d'appels simultanés.
  perform pg_advisory_xact_lock(hashtext('coach_guest_quota'));

  select coalesce(max(count), 0) into used
    from public.coach_guest_usage where day = today and key = any(p_keys);
  if used >= p_limit then
    return -1;
  end if;
  select coalesce(count, 0) into total
    from public.coach_guest_usage where day = today and key = 'global';
  if coalesce(total, 0) >= p_global then
    return -2;
  end if;

  foreach k in array p_keys || array['global'] loop
    insert into public.coach_guest_usage (key, day, count) values (k, today, 1)
    on conflict (key, day) do update set count = public.coach_guest_usage.count + 1;
  end loop;
  -- Ménage : on ne garde que les 7 derniers jours.
  delete from public.coach_guest_usage where day < today - 7;
  return p_limit - used - 1;
end;
$$;

revoke all on function public.coach_take_guest_quota(text[], int, int) from public, anon, authenticated;
grant execute on function public.coach_take_guest_quota(text[], int, int) to service_role;
