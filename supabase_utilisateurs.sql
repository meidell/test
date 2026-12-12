-- =========================================================
-- 1. Table des utilisateurs (e-mail, nom)
--    Le mot de passe n'est PAS ici : il reste dans auth.users (géré par Supabase)
-- =========================================================
create table if not exists public.profils (
  id         uuid primary key references auth.users(id) on delete cascade,
  email      text not null unique,
  nom        text not null,
  created_at timestamptz not null default now()
);

alter table public.profils enable row level security;

-- Les utilisateurs connectés peuvent voir les profils
create policy "profils lisibles par les connectés"
  on public.profils for select to authenticated
  using (true);

-- Chacun peut modifier uniquement son propre profil
create policy "modifier son propre profil"
  on public.profils for update to authenticated
  using (auth.uid() = id) with check (auth.uid() = id);

-- Création automatique du profil à chaque nouvel utilisateur
-- (inscription depuis la page OU ajout dans le tableau de bord Supabase)
create or replace function public.creer_profil()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.profils (id, email, nom)
  values (
    new.id,
    new.email,
    coalesce(nullif(new.raw_user_meta_data->>'nom', ''), split_part(new.email, '@', 1))
  );
  return new;
end;
$$;

drop trigger if exists apres_inscription on auth.users;
create trigger apres_inscription
  after insert on auth.users
  for each row execute function public.creer_profil();


-- =========================================================
-- 2. Les idées : seuls les utilisateurs connectés peuvent publier et voter
-- =========================================================
alter table public.idees
  add column if not exists user_id uuid default auth.uid() references auth.users(id);

-- AVANT d'exécuter ceci : dans Authentication > Policies > idees,
-- supprimez l'ancienne règle INSERT qui autorise "anon" (tout le monde).
create policy "les connectés peuvent publier"
  on public.idees for insert to authenticated
  with check (user_id = auth.uid());

-- Le vote est réservé aux utilisateurs connectés
revoke execute on function public.voter from public, anon;
grant  execute on function public.voter to authenticated;
