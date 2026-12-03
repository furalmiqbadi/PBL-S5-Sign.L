-- GABUNGAN MIGRASI PENDING — tempel seluruh isi file ini ke Supabase SQL Editor.
-- Aman dijalankan berulang (semua perintah pakai if not exists / drop if exists).
--
-- Isi:
--   1. Policy chat berbasis `conversations`  (chat bisa kirim pesan)
--   2. Policy baca `isi_materi` + `bab_materi` (semua submateri tampil)

-- =====================================================================
-- 1. CHAT: policy untuk tabel `conversations`
-- =====================================================================

alter table public.chat_messages
  add column if not exists conversation_id uuid,
  add column if not exists body text;

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  admin_id uuid references auth.users (id) on delete set null,
  peer_id uuid references auth.users (id) on delete cascade,
  judul text,
  last_message text default '',
  last_message_at timestamptz default now(),
  unread_count integer not null default 0,
  is_read_only boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists conversations_last_message_idx
  on public.conversations (last_message_at desc);

alter table public.conversations enable row level security;

create or replace function public.peserta_percakapan(p_conv uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversations c
    where c.id = p_conv
      and (
        c.user_id = (select auth.uid())
        or c.admin_id = (select auth.uid())
        or c.peer_id = (select auth.uid())
      )
  );
$$;

grant execute on function public.peserta_percakapan(uuid) to authenticated;
revoke all on function public.peserta_percakapan(uuid) from public, anon;

drop policy if exists "chat_messages_select_conversation" on public.chat_messages;
create policy "chat_messages_select_conversation"
  on public.chat_messages for select to authenticated
  using (
    conversation_id is not null
    and public.peserta_percakapan(conversation_id)
  );

drop policy if exists "chat_messages_insert_conversation" on public.chat_messages;
create policy "chat_messages_insert_conversation"
  on public.chat_messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and conversation_id is not null
    and public.peserta_percakapan(conversation_id)
  );

drop policy if exists "conversations_select_participant" on public.conversations;
create policy "conversations_select_participant"
  on public.conversations for select to authenticated
  using (
    user_id = (select auth.uid())
    or admin_id = (select auth.uid())
    or peer_id = (select auth.uid())
  );

drop policy if exists "conversations_insert_participant" on public.conversations;
create policy "conversations_insert_participant"
  on public.conversations for insert to authenticated
  with check (
    user_id = (select auth.uid())
    or admin_id = (select auth.uid())
    or peer_id = (select auth.uid())
  );

drop policy if exists "conversations_update_participant" on public.conversations;
create policy "conversations_update_participant"
  on public.conversations for update to authenticated
  using (
    user_id = (select auth.uid())
    or admin_id = (select auth.uid())
    or peer_id = (select auth.uid())
  )
  with check (
    user_id = (select auth.uid())
    or admin_id = (select auth.uid())
    or peer_id = (select auth.uid())
  );

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_messages'
  ) then
    alter publication supabase_realtime add table public.chat_messages;
  end if;
end;
$$;

-- =====================================================================
-- 2. MATERI: policy baca isi_materi + bab_materi untuk materi terbit
-- =====================================================================

alter table public.isi_materi enable row level security;
alter table public.bab_materi enable row level security;

drop policy if exists "isi_materi_select_published" on public.isi_materi;
create policy "isi_materi_select_published"
  on public.isi_materi for select to authenticated
  using (
    exists (
      select 1
      from public.materi m
      where m.id = isi_materi.materi_id
        and m.is_published
    )
  );

drop policy if exists "bab_materi_select_published" on public.bab_materi;
create policy "bab_materi_select_published"
  on public.bab_materi for select to authenticated
  using (
    exists (
      select 1
      from public.materi m
      where m.id = bab_materi.materi_id
        and m.is_published
    )
  );

grant select on public.isi_materi, public.bab_materi to authenticated;

-- Selesai.
