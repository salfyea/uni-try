-- Tabel lapisan AI (Gelombang 1). Terpisah dari schema.sql sampai digabung Danar (D1/D2).
-- Semua data pribadi memakai ON DELETE CASCADE agar ikut hilang saat baris users dihapus.
create table if not exists ai_consent(user_id integer primary key references users on delete cascade, version text not null, given integer not null);
create table if not exists persona_results(user_id integer primary key references users on delete cascade, payload text not null, created integer not null);
create table if not exists path_plans(user_id integer primary key references users on delete cascade, payload text not null, created integer not null);
create table if not exists path_steps(user_id integer not null references users on delete cascade, step_key text not null, state text not null, primary key(user_id, step_key));
create table if not exists ai_usage(user_id integer not null references users on delete cascade, kind text not null, day text not null, total integer not null, primary key(user_id, kind, day));
create table if not exists ai_budget(day text primary key, calls integer not null);
create table if not exists ai_cache(hash text primary key, payload text not null, created integer not null);
