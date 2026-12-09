-- Collection et wishlist de chaque utilisateur.
-- La sécurité par ligne (RLS) garantit que chacun ne voit que ses propres cartes.

create table public.collection_entries (
  user_id    uuid not null default auth.uid() references auth.users on delete cascade,
  card_id    text not null,
  foil       boolean not null default false,
  condition  text not null default 'nearMint',
  language   text not null default 'FR',
  quantity   integer not null check (quantity > 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, card_id, foil, condition, language)
);

create table public.wishlist_entries (
  user_id      uuid not null default auth.uid() references auth.users on delete cascade,
  card_id      text not null,
  target_price numeric(10, 2),
  updated_at   timestamptz not null default now(),
  primary key (user_id, card_id)
);

alter table public.collection_entries enable row level security;
alter table public.wishlist_entries enable row level security;

create policy "Chacun gère sa collection" on public.collection_entries
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Chacun gère sa wishlist" on public.wishlist_entries
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
