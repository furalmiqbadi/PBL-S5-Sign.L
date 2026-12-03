-- Samakan tabel chat warisan dengan skema yang dipakai RPC get_chat_rooms().
-- Aman dijalankan ulang. Jalankan setelah 20261116000000_hasil_kuis_rls.sql.

do $$
begin
  if to_regclass('public.chat_messages') is null
     or to_regclass('public.chat_rooms') is null then
    raise notice 'Tabel chat belum ada; migration dilewati.';
    return;
  end if;

  -- 1. chat_messages.room_id: backfill dari conversation_id lama.
  alter table public.chat_messages add column if not exists room_id uuid;

  update public.chat_messages
     set room_id = conversation_id
   where room_id is null
     and conversation_id is not null;

  if exists (
    select 1 from public.chat_messages where room_id is null
  ) then
    raise exception 'chat_messages.room_id masih NULL; periksa conversation_id.';
  end if;

  alter table public.chat_messages alter column room_id set not null;

  if not exists (
    select 1
    from pg_constraint c
    join pg_class t on t.oid = c.conrelid
    join pg_namespace n on n.oid = t.relnamespace
    where c.conname = 'chat_messages_room_id_fkey'
      and c.contype = 'f'
      and n.nspname = 'public'
      and t.relname = 'chat_messages'
  ) then
    alter table public.chat_messages
      add constraint chat_messages_room_id_fkey
      foreign key (room_id) references public.chat_rooms (id)
      on delete cascade;
  end if;

  create index if not exists chat_messages_room_created_idx
    on public.chat_messages (room_id, created_at desc);

  -- 2. chat_rooms.updated_at: dipakai RPC dan trigger notifikasi.
  alter table public.chat_rooms add column if not exists updated_at timestamptz;

  update public.chat_rooms
     set updated_at = coalesce(last_message_at, created_at)
   where updated_at is null;

  alter table public.chat_rooms alter column updated_at set default now();
  alter table public.chat_rooms alter column updated_at set not null;

  -- 3. Buang policy lama yang bertentangan dengan skema kanonik.
  drop policy if exists "chat_messages_delete" on public.chat_messages;
  drop policy if exists "chat_messages_insert" on public.chat_messages;
  drop policy if exists "chat_messages_select" on public.chat_messages;

  drop policy if exists "chat_messages_select_room_member" on public.chat_messages;
  create policy "chat_messages_select_room_member"
    on public.chat_messages for select to authenticated
    using (
      exists (
        select 1 from public.chat_room_members m
        where m.room_id = chat_messages.room_id
          and m.user_id = (select auth.uid())
          and chat_messages.created_at > m.cleared_at
      )
    );

  drop policy if exists "chat_messages_insert_as_self" on public.chat_messages;
  create policy "chat_messages_insert_as_self"
    on public.chat_messages for insert to authenticated
    with check (
      sender_id = (select auth.uid())
      and exists (
        select 1 from public.chat_room_members m
        where m.room_id = chat_messages.room_id
          and m.user_id = (select auth.uid())
      )
    );

  notify pgrst, 'reload schema';
end $$;
