create table if not exists users(id integer primary key, email text not null unique, password text not null);
create table if not exists tokens(hash text primary key, user_id integer not null references users, expires integer not null);
create table if not exists orgs(id integer primary key, name text not null, owner integer not null references users);
create table if not exists sprints(id integer primary key, org_id integer not null references orgs, title text not null, activity text not null, topic text not null, level text not null);
create table if not exists sessions(id integer primary key, sprint_id integer not null references sprints, starts integer not null, ends integer not null, location text not null, facilitator text not null, capacity integer check(capacity>0), published integer not null default 0);
create table if not exists bookings(session_id integer not null references sessions, user_id integer not null references users, attended integer not null default 0, primary key(session_id,user_id));
create table if not exists preferences(user_id integer primary key references users, interest text not null, goal text not null, available_from integer not null, available_until integer not null);
create table if not exists reflections(session_id integer not null,user_id integer not null, note text not null,next_step text not null,fit_clarity integer,primary key(session_id,user_id), foreign key(session_id,user_id) references bookings);




create table if not exists consent(user_id integer primary key references users, version text not null, accepted integer not null, verified integer not null);
create table if not exists verification(user_id integer primary key references users, hash text not null, sent integer not null, attempts integer not null);

create table if not exists withdrawals(user_id integer primary key references users, withdrawn_at integer not null);
create table if not exists anonymous_attendance(session_id integer primary key references sessions, total integer not null);

create table if not exists profiles(user_id integer primary key references users, payload text not null);

create table if not exists provider_members(org_id integer references orgs, user_id integer references users on delete cascade, role text not null, primary key(org_id,user_id));
create table if not exists community_providers(org_id integer primary key references orgs);
create table if not exists provider_profile(org_id integer primary key references orgs, description text not null, category text not null, join_url text, oprec_until text);
create table if not exists cancellations(session_id integer primary key references sessions, reason text not null);
create table if not exists activity_details(activity_id integer primary key references sprints, kind text not null default 'sprint', expectations text not null default '', requirements text not null default '', cost integer not null default 0, bring_items text not null default '', dress_code text not null default '');
create table if not exists session_campus(session_id integer primary key references sessions, campus text not null);
create table if not exists activity_events(user_id integer references users, activity_id integer references sprints, kind text not null, created integer not null);
create table if not exists reports(user_id integer references users, activity_id integer references sprints, reason text not null);
create table if not exists qr_keys(session_id integer primary key references sessions, secret blob not null);
create table if not exists qr_attempts(user_id integer primary key references users, bucket integer, attempts integer);
create table if not exists attendance_times(session_id integer,user_id integer,at integer not null,primary key(session_id,user_id),foreign key(session_id,user_id) references bookings);
create table if not exists notifications(id integer primary key,user_id integer not null references users,kind text not null,session_id integer references sessions,message text not null,created integer not null,read integer not null default 0);
create table if not exists cancellation_mail(notification_id integer primary key references notifications on delete cascade);

create table if not exists activity_preferences(
    activity_id integer primary key references sprints on delete cascade,
    goals text not null default '[]',
    formats text not null default '[]'
);

create table if not exists provider_moderation(
    org_id integer primary key references orgs,
    status text not null check(status in ('pending','verified','hidden'))
);
create table if not exists activity_report_reviews(
    activity_id integer primary key references sprints on delete cascade,
    reviewed_at integer not null
);

create table if not exists auth_throttle(
    key text primary key,
    window_start integer not null,
    failures integer not null
);

create table if not exists open_houses(
    id integer primary key,
    title text not null,
    starts integer not null,
    ends integer not null,
    location text not null,
    campus text not null default 'ganesha',
    published integer not null default 1
);
create table if not exists booths(
    id integer primary key,
    open_house_id integer not null references open_houses on delete cascade,
    org_id integer not null references orgs,
    secret blob not null,
    unique(open_house_id, org_id)
);
create table if not exists booth_visits(
    booth_id integer not null references booths on delete cascade,
    user_id integer not null references users on delete cascade,
    at integer not null,
    interested integer not null default 0,
    primary key(booth_id, user_id)
);
create table if not exists waitlist(
    session_id integer not null references sessions on delete cascade,
    user_id integer not null references users on delete cascade,
    joined integer not null,
    primary key(session_id, user_id)
);

create table if not exists buddy_posts(
    id integer primary key,
    session_id integer not null references sessions on delete cascade,
    user_id integer not null references users on delete cascade,
    alias text not null,
    note text not null default '',
    contact text not null default '',
    created integer not null,
    unique(session_id, user_id)
);
create table if not exists buddy_requests(
    id integer primary key,
    session_id integer not null references sessions on delete cascade,
    from_user integer not null references users on delete cascade,
    to_user integer not null references users on delete cascade,
    status text not null default 'pending' check(status in ('pending','accepted','declined')),
    created integer not null,
    unique(session_id, from_user, to_user)
);
create table if not exists buddy_reports(
    post_id integer not null references buddy_posts on delete cascade,
    user_id integer not null references users on delete cascade,
    created integer not null,
    primary key(post_id, user_id)
);

-- Jalur hapus akun tanpa masuk sudah dihapus; bersihkan sisa data lamanya.
drop table if exists deletion_codes;
delete from auth_throttle where key like 'recover:%';

create table if not exists ai_consent(user_id integer primary key references users on delete cascade, version text not null, given integer not null);
create table if not exists persona_results(user_id integer primary key references users on delete cascade, payload text not null, created integer not null);
create table if not exists path_plans(user_id integer primary key references users on delete cascade, payload text not null, created integer not null);
create table if not exists path_steps(user_id integer not null references users on delete cascade, step_key text not null, state text not null, primary key(user_id, step_key));
create table if not exists ai_usage(user_id integer not null references users on delete cascade, kind text not null, day text not null, total integer not null, primary key(user_id, kind, day));
create table if not exists ai_budget(day text primary key, calls integer not null);
create table if not exists ai_cache(hash text primary key, payload text not null, created integer not null);

create table if not exists trial_lessons(id integer primary key, slug text not null unique, content text not null, provider_id integer references orgs on delete set null);
create table if not exists trial_attempts(user_id integer not null references users on delete cascade,
    lesson_id integer not null references trial_lessons, rating integer not null check(rating between 1 and 5),
    signals text not null, note text not null, finished_at integer not null, primary key(user_id, lesson_id));
create table if not exists ai_meter(user_id integer not null references users on delete cascade, day text not null,
    model text not null, calls integer not null, input_tokens integer not null, output_tokens integer not null,
    latency_ms integer not null, primary key(user_id, day, model));
