begin;
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create schema if not exists lektur_private;
revoke all on schema lektur_private from public, anon, authenticated;

create function lektur_private.normalize(value text) returns text
language sql immutable strict set search_path = '' as $$
  select lower(regexp_replace(btrim(value), '[[:space:]]+', ' ', 'g'));
$$;

create table public.lektur_students (
  id uuid primary key default gen_random_uuid(),
  school text not null check (school in ('SMA Kartika XIX-2 Bandung','SMAN 23 Bandung','SMA Pasundan 2 Bandung')),
  classroom text not null check (classroom in ('XI-1','XI-2','XI-3','XI-4','XI-5','XI-6')),
  full_name text not null check (length(btrim(full_name)) between 2 and 100),
  school_key text generated always as (lektur_private.normalize(school)) stored,
  classroom_key text generated always as (lektur_private.normalize(classroom)) stored,
  name_key text generated always as (lektur_private.normalize(full_name)) stored,
  completed_count integer not null default 0 check (completed_count between 0 and 3),
  final_reflection jsonb check (final_reflection is null or jsonb_typeof(final_reflection) = 'array'),
  registered_at timestamptz not null default now(),
  unique (school_key, classroom_key, name_key)
);
create index lektur_students_scope_idx on public.lektur_students(school, classroom, full_name);

create table public.lektur_unit_progress (
  student_id uuid not null references public.lektur_students(id) on delete cascade,
  unit_index integer not null check (unit_index between 0 and 2),
  planning jsonb check (planning is null or jsonb_typeof(planning) = 'array'),
  monitoring jsonb not null default '[]' check (jsonb_typeof(monitoring) = 'array'),
  answers jsonb not null default '[]' check (jsonb_typeof(answers) = 'array'),
  feedback jsonb not null default '[]' check (jsonb_typeof(feedback) = 'array'),
  essay text,
  score integer check (score between 0 and 100),
  reflection jsonb check (reflection is null or jsonb_typeof(reflection) = 'array'),
  started_at timestamptz not null default now(),
  completed_at timestamptz,
  primary key (student_id, unit_index)
);

create table lektur_private.answer_keys (
  unit_index integer not null check (unit_index between 0 and 2),
  question_index integer not null check (question_index between 0 and 5),
  kind text not null check (kind in ('single','check','match')),
  option_count integer not null,
  correct_answer jsonb not null,
  explanation text not null,
  primary key (unit_index, question_index)
);
create table lektur_private.staff_access (
  id uuid primary key default gen_random_uuid(),
  label text not null,
  role text not null check (role in ('teacher','researcher')),
  school text check (
    (role = 'teacher' and school in ('SMA Kartika XIX-2 Bandung','SMAN 23 Bandung','SMA Pasundan 2 Bandung'))
    or (role = 'researcher' and school is null)
  ),
  code_hash bytea not null unique check (octet_length(code_hash) = 32),
  active boolean not null default true
);
create table lektur_private.sessions (
  token_hash bytea primary key check (octet_length(token_hash) = 32),
  actor_type text not null check (actor_type in ('student','staff')),
  actor_id uuid not null,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

alter table public.lektur_students enable row level security;
alter table public.lektur_unit_progress enable row level security;
alter table lektur_private.answer_keys enable row level security;
alter table lektur_private.staff_access enable row level security;
alter table lektur_private.sessions enable row level security;
revoke all on public.lektur_students, public.lektur_unit_progress from public, anon, authenticated;
revoke all on all tables in schema lektur_private from public, anon, authenticated;

insert into lektur_private.staff_access(label,role,school,code_hash) values
('Guru SMA Kartika XIX-2 Bandung','teacher','SMA Kartika XIX-2 Bandung',decode('ba51eb023ac40ba43aba43653023a2a2861c6a07272fec5a8f67dd197a367036','hex')),
('Guru SMAN 23 Bandung','teacher','SMAN 23 Bandung',decode('0c5a16d5a585d9df27148b01986a8485d865a4f32ae265ba686c1ad865f4c97b','hex')),
('Guru SMA Pasundan 2 Bandung','teacher','SMA Pasundan 2 Bandung',decode('ad5fc95c9f5f5e9a1c57b43a178e2b59b6af7a79da29f1e547c79529ecce373c','hex')),
('Peneliti / Validator','researcher',null,decode('9c111d42d0f39b2e5a80fbae11a2f08809ef40053898226d9e6d9b1ce3f17695','hex'));

create function lektur_private.valid_text(value jsonb, allow_empty boolean default false)
returns boolean language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(value) = 'string' and length(value #>> '{}') <= 3000
    and (allow_empty or value #>> '{}' ~ '[^[:space:]]'), false);
$$;
create function lektur_private.valid_list(value jsonb, size integer, multi_at integer default -1)
returns boolean language plpgsql immutable set search_path = '' as $$
declare item jsonb; position integer := 0;
begin
  if jsonb_typeof(value) is distinct from 'array' or jsonb_array_length(value) <> size then return false; end if;
  for item in select * from jsonb_array_elements(value) loop
    if position = multi_at then
      if jsonb_typeof(item) is distinct from 'array' or jsonb_array_length(item) not between 1 and 5 or
        exists (select 1 from jsonb_array_elements(item) x where not lektur_private.valid_text(x)) then return false; end if;
    elsif not lektur_private.valid_text(item) then return false;
    end if;
    position := position + 1;
  end loop;
  return true;
end;
$$;
create function lektur_private.session_actor(p_token text, p_type text)
returns uuid language sql security definer set search_path = '' as $$
  select actor_id from lektur_private.sessions
  where token_hash = extensions.digest(p_token,'sha256') and actor_type = p_type and expires_at > now();
$$;
create function lektur_private.student_json(p_id uuid)
returns jsonb language sql security definer set search_path = '' as $$
  select jsonb_build_object(
    'id',s.id,'name',s.full_name,'school',s.school,'classroom',s.classroom,
    'registeredAt',s.registered_at,'final',s.final_reflection,
    'units',coalesce((select jsonb_agg(jsonb_build_object(
      'planning',p.planning,'monitoring',p.monitoring,'answers',p.answers,'feedback',p.feedback,
      'essay',p.essay,'score',p.score,'reflection',p.reflection,'completedAt',p.completed_at
    ) order by p.unit_index) from public.lektur_unit_progress p where p.student_id=s.id),'[]'::jsonb)
  ) from public.lektur_students s where s.id=p_id;
$$;
create function lektur_private.issue_session(p_type text, p_id uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare token text := encode(extensions.gen_random_bytes(32),'hex');
begin
  delete from lektur_private.sessions where expires_at <= now();
  insert into lektur_private.sessions(token_hash,actor_type,actor_id,expires_at)
  values(extensions.digest(token,'sha256'),p_type,p_id,now()+interval '7 days');
  return token;
end;
$$;

create function public.lektur_login_student(p_school text,p_classroom text,p_name text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare student public.lektur_students; token text;
begin
  if p_school not in ('SMA Kartika XIX-2 Bandung','SMAN 23 Bandung','SMA Pasundan 2 Bandung') or
     p_classroom not in ('XI-1','XI-2','XI-3','XI-4','XI-5','XI-6') or length(btrim(p_name)) not between 2 and 100
  then raise exception 'Lengkapi sekolah, rombel, dan nama lengkap.'; end if;
  insert into public.lektur_students(school,classroom,full_name) values(p_school,p_classroom,btrim(regexp_replace(p_name,'[[:space:]]+',' ','g')))
  on conflict(school_key,classroom_key,name_key) do update set full_name=excluded.full_name
  returning * into student;
  token := lektur_private.issue_session('student',student.id);
  return jsonb_build_object('token',token,'session',jsonb_build_object('role','student','student',lektur_private.student_json(student.id)));
end;
$$;
create function public.lektur_login_staff(p_code text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare staff lektur_private.staff_access; token text;
begin
  select * into staff from lektur_private.staff_access where active and code_hash=extensions.digest(p_code,'sha256');
  if not found then raise exception 'Kode akses tidak sesuai.'; end if;
  token := lektur_private.issue_session('staff',staff.id);
  return jsonb_build_object('token',token,'session',jsonb_build_object('role','teacher','name',staff.label,'staffRole',staff.role,'school',staff.school));
end;
$$;
create function public.lektur_restore(p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare actor uuid; staff lektur_private.staff_access;
begin
  actor := lektur_private.session_actor(p_token,'student');
  if actor is not null then return jsonb_build_object('role','student','student',lektur_private.student_json(actor)); end if;
  actor := lektur_private.session_actor(p_token,'staff');
  if actor is not null then
    select * into staff from lektur_private.staff_access where lektur_private.staff_access.id=actor and active;
    if found then return jsonb_build_object('role','teacher','name',staff.label,'staffRole',staff.role,'school',staff.school); end if;
  end if;
  raise exception 'Sesi tidak tersedia. Silakan masuk kembali.';
end;
$$;
create function public.lektur_logout(p_token text)
returns void language sql security definer set search_path = '' as $$
  delete from lektur_private.sessions where token_hash=extensions.digest(p_token,'sha256');
$$;

create function public.lektur_staff_students(p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare actor uuid; staff lektur_private.staff_access;
begin
  actor := lektur_private.session_actor(p_token,'staff');
  select * into staff from lektur_private.staff_access where lektur_private.staff_access.id=actor and active;
  if not found then raise exception 'Akses staf tidak tersedia.'; end if;
  return coalesce((select jsonb_agg(lektur_private.student_json(s.id) order by s.school,s.classroom,s.full_name)
    from public.lektur_students s where staff.role='researcher' or s.school=staff.school),'[]'::jsonb);
end;
$$;

create function public.lektur_submit(p_token text,p_unit integer,p_kind text,p_part integer,p_value jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare sid uuid; student public.lektur_students; progress public.lektur_unit_progress; answer_key lektur_private.answer_keys;
  selected jsonb; is_correct boolean; total integer;
begin
  sid := lektur_private.session_actor(p_token,'student');
  if sid is null then raise exception 'Masuk kembali sebelum mengirim.'; end if;
  select * into student from public.lektur_students where id=sid for update;
  if p_kind='final' then
    if student.final_reflection=p_value then return lektur_private.student_json(sid); end if;
    if student.completed_count<>3 or student.final_reflection is not null or not lektur_private.valid_list(p_value,5)
    then raise exception 'Refleksi akhir belum terbuka, tidak valid, atau sudah dikirim.'; end if;
    update public.lektur_students set final_reflection=p_value where id=sid;
    return lektur_private.student_json(sid);
  end if;
  if p_unit not between 0 and 2 or p_unit>student.completed_count then raise exception 'Unit belum terbuka.'; end if;
  insert into public.lektur_unit_progress(student_id,unit_index) values(sid,p_unit) on conflict do nothing;
  select * into progress from public.lektur_unit_progress where student_id=sid and unit_index=p_unit for update;
  if p_kind='start' then null;
  elsif p_kind='planning' then
    if progress.planning=p_value then return lektur_private.student_json(sid); end if;
    if progress.planning is not null or not lektur_private.valid_list(p_value,3) then raise exception 'Respons Planning tidak valid atau sudah terkunci.'; end if;
    update public.lektur_unit_progress set planning=p_value where student_id=sid and unit_index=p_unit;
  elsif p_kind='monitor' then
    if progress.monitoring->p_part=p_value then return lektur_private.student_json(sid); end if;
    if progress.planning is null or p_part<>jsonb_array_length(progress.monitoring) or p_part not between 0 and 2 or
      jsonb_typeof(p_value)<>'object' or not lektur_private.valid_text(p_value->'response') or
      not lektur_private.valid_text(p_value->'notes',true) or jsonb_typeof(p_value->'checks')<>'array' or
      jsonb_array_length(p_value->'checks')>4 or exists(select 1 from jsonb_array_elements(p_value->'checks') x where not lektur_private.valid_text(x))
    then raise exception 'Blok Monitoring tidak valid, belum terbuka, atau sudah terkunci.'; end if;
    update public.lektur_unit_progress set monitoring=monitoring||jsonb_build_array(p_value) where student_id=sid and unit_index=p_unit;
  elsif p_kind='question' then
    if progress.answers->p_part=p_value then return lektur_private.student_json(sid); end if;
    if jsonb_array_length(progress.monitoring)<>3 or p_part<>jsonb_array_length(progress.answers) or p_part not between 0 and 5
    then raise exception 'Soal belum terbuka atau sudah terkunci.'; end if;
    select * into answer_key from lektur_private.answer_keys where unit_index=p_unit and question_index=p_part;
    if answer_key.kind='single' then selected=jsonb_build_array(p_value);
    elsif answer_key.kind='check' then
      select jsonb_agg(x order by x) into selected from (select distinct x from jsonb_array_elements(p_value) x) q;
      if jsonb_array_length(selected)<>jsonb_array_length(p_value) then raise exception 'Pilihan tidak valid.'; end if;
    else selected=p_value; end if;
    if jsonb_typeof(selected)<>'array' or jsonb_array_length(selected)<1 or
      (answer_key.kind='match' and jsonb_array_length(selected)<>jsonb_array_length(answer_key.correct_answer)) or
      exists(select 1 from jsonb_array_elements(selected) x where jsonb_typeof(x)<>'string' or x#>>'{}'!~'^[0-9]$' or (x#>>'{}')::int>=answer_key.option_count)
    then raise exception 'Pilihan tidak valid.'; end if;
    is_correct := selected=answer_key.correct_answer;
    update public.lektur_unit_progress set answers=answers||jsonb_build_array(p_value),
      feedback=feedback||jsonb_build_array(jsonb_build_object('correct',is_correct,'points',case when not is_correct then 0 when answer_key.kind='single' then 15 else 20 end,'key',answer_key.correct_answer,'explanation',answer_key.explanation))
      where student_id=sid and unit_index=p_unit;
  elsif p_kind='essay' then
    if to_jsonb(progress.essay)=p_value then return lektur_private.student_json(sid); end if;
    if jsonb_array_length(progress.answers)<>6 or progress.essay is not null or not lektur_private.valid_text(p_value)
    then raise exception 'Esai tidak valid, belum terbuka, atau sudah terkunci.'; end if;
    select sum((x->>'points')::int) into total from jsonb_array_elements(progress.feedback) x;
    update public.lektur_unit_progress set essay=p_value#>>'{}',score=total where student_id=sid and unit_index=p_unit;
  elsif p_kind='reflection' then
    if progress.reflection=p_value then return lektur_private.student_json(sid); end if;
    if progress.score is null or progress.reflection is not null or not lektur_private.valid_list(p_value,5,0)
    then raise exception 'Refleksi tidak valid, belum terbuka, atau sudah terkunci.'; end if;
    update public.lektur_unit_progress set reflection=p_value,completed_at=now() where student_id=sid and unit_index=p_unit;
    update public.lektur_students set completed_count=completed_count+1 where id=sid;
  else raise exception 'Aktivitas tidak dikenal.'; end if;
  return lektur_private.student_json(sid);
end;
$$;

revoke all on all functions in schema lektur_private from public,anon,authenticated;
revoke all on function public.lektur_login_student(text,text,text),public.lektur_login_staff(text),
  public.lektur_restore(text),public.lektur_logout(text),public.lektur_staff_students(text),
  public.lektur_submit(text,integer,text,integer,jsonb) from public,anon,authenticated;
grant execute on function public.lektur_login_student(text,text,text),public.lektur_login_staff(text),
  public.lektur_restore(text),public.lektur_logout(text),public.lektur_staff_students(text),
  public.lektur_submit(text,integer,text,integer,jsonb) to anon,authenticated;
commit;
