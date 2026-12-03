import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_model.dart';

/// Service chat yang memakai skema kanonik Supabase: `chat_rooms`,
/// `chat_room_members`, `chat_messages`, dan RPC `get_chat_rooms`,
/// `get_chat_contacts` serta read receipt.
class ChatService {
  final SupabaseClient? _customClient;

  ChatService({SupabaseClient? client}) : _customClient = client;

  SupabaseClient? get _safeClient {
    if (_customClient != null) return _customClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  SupabaseClient _requireClient() {
    final client = _safeClient;
    if (client == null) {
      throw Exception(
        'Supabase belum terhubung. Periksa koneksi internet lalu coba lagi.',
      );
    }
    return client;
  }

  String? get _myId => _safeClient?.auth.currentUser?.id;

  bool get _punyaSesi => _myId != null;

  String _teks(Object? value, String fallback) {
    final teks = value is String ? value.trim() : '';
    return teks.isEmpty ? fallback : teks;
  }

  String? _teksOpsional(Object? value) {
    final teks = value is String ? value.trim() : '';
    return teks.isEmpty ? null : teks;
  }

  DateTime? _waktu(Object? value) {
    if (value is DateTime) return value.toLocal();
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  /// Daftar ruang percakapan pengguna dari RPC `get_chat_rooms`.
  Future<List<ChatRoom>> getChatRooms() async {
    final client = _requireClient();
    if (!_punyaSesi) return const [];
    try {
      final rows = await client.rpc('get_chat_rooms') as List<dynamic>;
      return rows.map((value) {
        final row = Map<String, dynamic>.from(value as Map);
        return ChatRoom(
          id: row['id'].toString(),
          name: _teks(row['name'], 'Percakapan'),
          avatarUrl: row['avatar_url'] as String?,
          lastMessage: (row['last_message'] as String?) ?? '',
          lastMessageTime: _waktu(row['last_message_time']) ?? DateTime.now(),
          unreadCount: (row['unread_count'] as num?)?.toInt() ?? 0,
          isGroup: row['is_group'] as bool? ?? false,
          memberCount: (row['member_count'] as num?)?.toInt(),
          lastSenderName: _teksOpsional(row['last_sender_name']),
        );
      }).toList();
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal memuat percakapan: ${e.message}');
      throw Exception('Gagal memuat percakapan. Coba lagi.');
    } catch (e) {
      debugPrint('[Chat] Gagal memuat percakapan: $e');
      throw Exception(
        'Tidak dapat memuat percakapan. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  /// Kontak dari RPC `get_chat_contacts` (profil lain tidak dibaca langsung).
  Future<List<ChatContact>> getContacts() async {
    final client = _requireClient();
    if (!_punyaSesi) return const [];
    try {
      final rows = await client.rpc('get_chat_contacts') as List<dynamic>;
      return rows.map((value) {
        final row = Map<String, dynamic>.from(value as Map);
        final username = _teks(row['username'], '');
        return ChatContact(
          id: row['user_id'].toString(),
          name: _teks(row['full_name'], _teks(username, 'Pengguna')),
          username: username,
          avatarUrl: row['avatar_url'] as String?,
        );
      }).toList();
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal memuat kontak: ${e.message}');
      return const [];
    } catch (e) {
      debugPrint('[Chat] Gagal memuat kontak: $e');
      return const [];
    }
  }

  /// Riwayat pesan satu ruang, dengan status baca dari lawan bicara.
  Future<List<ChatMessage>> getMessages(String roomId) async {
    final client = _requireClient();
    final me = _myId;
    final readAt = await getRoomReadAt(roomId);
    try {
      final rows = await client
          .from('chat_messages')
          .select('id, room_id, sender_id, body, created_at')
          .eq('room_id', roomId)
          .order('created_at', ascending: true);
      return rows.map((row) {
        final senderId = row['sender_id']?.toString() ?? '';
        final waktu = _waktu(row['created_at']) ?? DateTime.now();
        final adalahAku = senderId == me;
        return ChatMessage(
          id: row['id'].toString(),
          roomId: row['room_id']?.toString() ?? roomId,
          senderId: senderId,
          text: (row['body'] as String?) ?? '',
          time: waktu,
          isMe: adalahAku,
          isRead: adalahAku && readAt != null && !waktu.isAfter(readAt),
        );
      }).toList();
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal memuat pesan: ${e.message}');
      throw Exception('Gagal memuat pesan. Coba lagi.');
    } catch (e) {
      debugPrint('[Chat] Gagal memuat pesan: $e');
      throw Exception('Gagal memuat pesan. Coba lagi.');
    }
  }

  /// Stream pesan baru pada [roomId] via Realtime `chat_messages`.
  Stream<ChatMessage> watchMessages(String roomId) {
    final client = _safeClient;
    final me = _myId;
    if (client == null || me == null) return const Stream.empty();

    late StreamController<ChatMessage> controller;
    RealtimeChannel? channel;
    controller = StreamController<ChatMessage>.broadcast(
      onListen: () {
        channel = client
            .channel(
              'chat_messages:$roomId:${DateTime.now().millisecondsSinceEpoch}',
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'chat_messages',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'room_id',
                value: roomId,
              ),
              callback: (payload) {
                if (controller.isClosed) return;
                final row = payload.newRecord;
                final senderId = row['sender_id']?.toString() ?? '';
                controller.add(
                  ChatMessage(
                    id: row['id']?.toString() ?? '',
                    roomId: row['room_id']?.toString() ?? roomId,
                    senderId: senderId,
                    text: (row['body'] as String?) ?? '',
                    time: _waktu(row['created_at']) ?? DateTime.now(),
                    isMe: senderId == me,
                  ),
                );
              },
            )
            .subscribe();
      },
      onCancel: () {
        channel?.unsubscribe();
        controller.close();
      },
    );
    return controller.stream;
  }

  /// Stream perubahan pada daftar ruang (pesan atau keanggotaan baru).
  Stream<void> watchRoomListChanges() {
    final client = _safeClient;
    if (client == null || !_punyaSesi) return const Stream.empty();

    late StreamController<void> controller;
    RealtimeChannel? channel;
    controller = StreamController<void>.broadcast(
      onListen: () {
        channel = client
            .channel(
              'chat_room_changes:${DateTime.now().millisecondsSinceEpoch}',
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'chat_messages',
              callback: (_) {
                if (!controller.isClosed) controller.add(null);
              },
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'chat_room_members',
              callback: (_) {
                if (!controller.isClosed) controller.add(null);
              },
            )
            .subscribe();
      },
      onCancel: () {
        channel?.unsubscribe();
        controller.close();
      },
    );
    return controller.stream;
  }

  /// Mengirim pesan ke [roomId]; hanya kolom kanonik yang ditulis.
  Future<ChatMessage> sendMessage({
    required String roomId,
    required String text,
  }) async {
    final client = _requireClient();
    final me = _myId;
    if (me == null) {
      throw Exception('Kamu harus masuk dulu untuk mengirim pesan.');
    }
    final teksPesan = text.trim();
    if (teksPesan.isEmpty) throw Exception('Pesan tidak boleh kosong.');

    try {
      final row = await client
          .from('chat_messages')
          .insert({'room_id': roomId, 'sender_id': me, 'body': teksPesan})
          .select('id, room_id, sender_id, body, created_at')
          .single();
      return ChatMessage(
        id: row['id'].toString(),
        roomId: row['room_id']?.toString() ?? roomId,
        senderId: row['sender_id']?.toString() ?? me,
        text: (row['body'] as String?) ?? teksPesan,
        time: _waktu(row['created_at']) ?? DateTime.now(),
        isMe: true,
      );
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal mengirim pesan: ${e.message}');
      throw Exception('Pesan gagal terkirim. Coba lagi.');
    } catch (e) {
      debugPrint('[Chat] Gagal mengirim pesan: $e');
      throw Exception('Pesan gagal terkirim. Coba lagi.');
    }
  }

  /// Menandai ruang sebagai dibaca melalui RPC `mark_chat_room_read`.
  Future<void> markRoomRead(String roomId) async {
    final client = _safeClient;
    if (client == null || !_punyaSesi) return;
    try {
      await client.rpc(
        'mark_chat_room_read',
        params: {'target_room_id': roomId},
      );
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal menandai dibaca: ${e.message}');
    } catch (e) {
      debugPrint('[Chat] Gagal menandai dibaca: $e');
    }
  }

  /// Waktu baca lawan bicara; null bila RPC belum tersedia atau belum dibaca.
  Future<DateTime?> getRoomReadAt(String roomId) async {
    final client = _safeClient;
    if (client == null || !_punyaSesi) return null;
    try {
      final value = await client.rpc(
        'get_chat_room_read_at',
        params: {'target_room_id': roomId},
      );
      return _waktu(value);
    } catch (e) {
      debugPrint('[Chat] Gagal membaca status baca: $e');
      return null;
    }
  }

  /// Stream waktu baca lawan bicara yang berubah secara realtime.
  Stream<DateTime?> watchRoomReadState(String roomId) {
    final client = _safeClient;
    if (client == null || !_punyaSesi) return const Stream.empty();

    late StreamController<DateTime?> controller;
    RealtimeChannel? channel;
    Timer? debounce;
    controller = StreamController<DateTime?>.broadcast(
      onListen: () {
        channel = client
            .channel(
              'chat_read_state:$roomId:${DateTime.now().millisecondsSinceEpoch}',
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'chat_room_members',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'room_id',
                value: roomId,
              ),
              callback: (_) {
                debounce?.cancel();
                debounce = Timer(const Duration(milliseconds: 150), () async {
                  if (controller.isClosed) return;
                  try {
                    controller.add(await getRoomReadAt(roomId));
                  } catch (e) {
                    debugPrint('[Chat] Gagal menyinkronkan status baca: $e');
                  }
                });
              },
            )
            .subscribe();
      },
      onCancel: () {
        debounce?.cancel();
        channel?.unsubscribe();
        controller.close();
      },
    );
    return controller.stream;
  }

  /// Menyembunyikan riwayat ruang bagi pengguna saat ini.
  Future<void> clearMessages(String roomId) async {
    final client = _safeClient;
    if (client == null || !_punyaSesi) return;
    try {
      await client.rpc(
        'clear_chat_room_history',
        params: {'target_room_id': roomId},
      );
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal membersihkan riwayat: ${e.message}');
      throw Exception('Gagal membersihkan riwayat. Coba lagi.');
    } catch (e) {
      debugPrint('[Chat] Gagal membersihkan riwayat: $e');
      throw Exception('Gagal membersihkan riwayat. Coba lagi.');
    }
  }

  /// Mengubah status bisu ruang melalui RPC `set_chat_room_muted`.
  Future<void> setRoomMuted(String roomId, bool muted) async {
    final client = _safeClient;
    if (client == null || !_punyaSesi) return;
    try {
      await client.rpc(
        'set_chat_room_muted',
        params: {'target_room_id': roomId, 'muted': muted},
      );
    } catch (e) {
      debugPrint('[Chat] Gagal mengubah status notifikasi: $e');
    }
  }

  /// Membuat atau memakai ulang ruang percakapan langsung dengan [contact].
  Future<ChatRoom> createRoom(ChatContact contact) async {
    final client = _requireClient();
    if (!_punyaSesi) {
      throw Exception('Kamu harus masuk dulu untuk memulai chat.');
    }
    try {
      final roomId = await client.rpc(
        'get_or_create_direct_chat',
        params: {'target_user_id': contact.id},
      ) as String;
      try {
        return await getChatRoomById(roomId);
      } catch (_) {
        return ChatRoom(
          id: roomId,
          name: contact.name,
          avatarUrl: contact.avatarUrl,
          lastMessage: '',
          lastMessageTime: DateTime.now(),
          peerId: contact.id,
        );
      }
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal membuat percakapan: ${e.message}');
      throw Exception('Gagal memulai percakapan. Coba lagi.');
    } catch (e) {
      debugPrint('[Chat] Gagal membuat percakapan: $e');
      throw Exception('Gagal memulai percakapan. Coba lagi.');
    }
  }

  /// Mencari satu ruang dari daftar `get_chat_rooms`.
  Future<ChatRoom> getChatRoomById(String roomId) async {
    final rooms = await getChatRooms();
    return rooms.firstWhere(
      (room) => room.id == roomId,
      orElse: () => throw StateError('Percakapan tidak ditemukan.'),
    );
  }

  /// Membuat ruang grup baru melalui RPC `create_chat_group`.
  Future<ChatRoom> createGroup({
    required String name,
    required List<String> memberIds,
  }) async {
    final client = _requireClient();
    if (!_punyaSesi) {
      throw Exception('Kamu harus masuk dulu untuk membuat grup.');
    }
    try {
      final roomId = await client.rpc(
        'create_chat_group',
        params: {'group_name': name, 'member_ids': memberIds},
      ) as String;
      return ChatRoom(
        id: roomId,
        name: name.trim(),
        lastMessage: '',
        lastMessageTime: DateTime.now(),
        isGroup: true,
        memberCount: memberIds.length + 1,
      );
    } on PostgrestException catch (e) {
      debugPrint('[Chat] Gagal membuat grup: ${e.message}');
      throw Exception('Gagal membuat grup. Coba lagi.');
    } catch (e) {
      debugPrint('[Chat] Gagal membuat grup: $e');
      throw Exception('Gagal membuat grup. Coba lagi.');
    }
  }
}
