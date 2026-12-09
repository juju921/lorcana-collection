-- Decks de chaque utilisateur. Les cartes sont stockées en JSON : { "id_carte": quantité }.

create table public.decks (
  id         uuid primary key,
  user_id    uuid not null default auth.uid() references auth.users on delete cascade,
  name       text not null,
  format     text not null default 'core',
  cards      jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create index decks_user_id_idx on public.decks (user_id);

alter table public.decks enable row level security;

create policy "Chacun gère ses decks" on public.decks
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
