-- Mur des idées : à coller dans Supabase → SQL Editor → Run

-- 1. La table
create table idees (
  id bigint generated always as identity primary key,
  texte text not null check (char_length(texte) between 3 and 200),
  auteur text not null default 'Anonyme' check (char_length(auteur) <= 40),
  votes int not null default 0,
  created_at timestamptz not null default now()
);

-- 2. Sécurité : Row Level Security (RLS)
--    Le site public peut LIRE et AJOUTER, mais pas modifier ni supprimer.
alter table idees enable row level security;

grant select, insert on idees to anon;

create policy "lecture publique" on idees
  for select to anon using (true);

create policy "ajout public" on idees
  for insert to anon with check (votes = 0);

-- 3. Voter : une fonction qui ne peut faire QU'UNE chose (+1 vote)
create or replace function voter(idee_id bigint)
returns void
language sql
security definer
set search_path = public
as $$
  update idees set votes = votes + 1 where id = idee_id;
$$;

grant execute on function voter(bigint) to anon;

-- 4. Temps réel : diffuser chaque changement aux navigateurs connectés
alter publication supabase_realtime add table idees;
