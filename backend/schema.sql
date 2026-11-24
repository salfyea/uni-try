create table if not exists users(id integer primary key, email text not null unique, password text not null);
create table if not exists tokens(hash text primary key, user_id integer not null references users, expires integer not null);
create table if not exists orgs(id integer primary key, name text not null, owner integer not null references users);

