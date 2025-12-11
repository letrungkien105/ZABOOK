// lib/screens/chat_list_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/chat_screen.dart';
import 'package:zalo_app/screens/create_group_screen.dart';
import 'package:zalo_app/screens/profile_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser;

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tin nhắn')),
        body: const Center(child: Text('Vui lòng đăng nhập để xem tin nhắn.')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tin nhắn'),
        actions: [
          IconButton(
            icon: const Icon(Icons.group_add_outlined),
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (context) => const CreateGroupScreen()));
            },
            tooltip: 'Tạo nhóm mới',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: _currentUser!.uid)
            .orderBy('lastMessageTimestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Đã xảy ra lỗi!'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Bạn chưa có cuộc trò chuyện nào.'));
          }

          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final doc = snapshot.data!.docs[index];
              final chatData = doc.data() as Map<String, dynamic>;
              
              // --- LOGIC MỚI: Mốc thời gian xóa ---
              // Lấy mốc thời gian mình đã xóa (nếu có)
              final clearedAtData = chatData['chat_cleared_at'] as Map<String, dynamic>?;
              final myClearedAt = clearedAtData?[_currentUser!.uid] as Timestamp?;
              
              // Nếu tin nhắn cuối cùng CŨ HƠN mốc thời gian xóa -> Ẩn
              final lastMessageTimestamp = chatData['lastMessageTimestamp'] as Timestamp?;
              if (myClearedAt != null && lastMessageTimestamp != null) {
                if (lastMessageTimestamp.compareTo(myClearedAt) <= 0) {
                  return const SizedBox.shrink(); // Ẩn item này
                }
              }

              return Card(
                key: ValueKey(doc.id), 
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: ChatListItem(chatDoc: doc),
              );
            },
          );
        },
      ),
    );
  }
}

class ChatListItem extends StatefulWidget {
  final DocumentSnapshot chatDoc;

  const ChatListItem({super.key, required this.chatDoc});

  @override
  State<ChatListItem> createState() => _ChatListItemState();
}

class _ChatListItemState extends State<ChatListItem> {
  final _currentUser = FirebaseAuth.instance.currentUser!;
  String _displayTitle = 'Đang tải...';
  String? _targetUserId; // Dùng để điều hướng đến profile (nếu là chat 1-1)

  @override
  void initState() {
    super.initState();
    _getChatInfo();
  }
  
  @override
  void didUpdateWidget(covariant ChatListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chatDoc.id != oldWidget.chatDoc.id || 
        widget.chatDoc.data() != oldWidget.chatDoc.data()) {
      _getChatInfo();
    }
  }

  void _getChatInfo() async {
    final chatData = widget.chatDoc.data() as Map<String, dynamic>;
    final List<dynamic> participants = chatData['participants'] ?? [];
    final String? groupName = chatData['groupName'];

    // 1. Nếu là Nhóm có tên
    if (groupName != null && groupName.isNotEmpty) {
      if (mounted) setState(() => _displayTitle = groupName);
      return;
    }

    // 2. Nếu là Nhóm chưa có tên hoặc Chat 1-1
    final otherUserIds = participants.where((id) => id != _currentUser.uid).toList();

    if (otherUserIds.isEmpty) {
      if (mounted) setState(() => _displayTitle = 'Chỉ mình tôi');
      return;
    }

    // Nếu là Chat 1-1
    if (otherUserIds.length == 1) {
      _targetUserId = otherUserIds.first;
      try {
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(_targetUserId).get();
        if (userDoc.exists && mounted) {
          setState(() {
            // LOGIC ƯU TIÊN: DisplayName -> Email -> 'Người dùng'
            String? displayName = userDoc.data()?['displayName'];
            if (displayName == null || displayName.trim().isEmpty) {
              displayName = userDoc.data()?['email'];
            }
            _displayTitle = displayName ?? 'Người dùng';
          });
        }
      } catch (e) {
        debugPrint('Error fetching user info: $e');
      }
    } 
    // Nếu là Nhóm chưa có tên
    else {
      if (mounted) setState(() => _displayTitle = 'Nhóm ${otherUserIds.length + 1} thành viên');
    }
  }

  void _navigateToProfile() {
    if (_targetUserId != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (context) => ProfileScreen(userId: _targetUserId)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatData = widget.chatDoc.data() as Map<String, dynamic>;
    final lastMessageTimestamp = chatData['lastMessageTimestamp'] as Timestamp?;
    final lastReadData = chatData['lastRead'] as Map<String, dynamic>?;
    final myLastReadTimestamp = lastReadData?[_currentUser.uid] as Timestamp?;
    final groupName = chatData['groupName'];

    bool isUnread = false;
    if (lastMessageTimestamp != null) {
      if (myLastReadTimestamp == null) {
         if (chatData['lastMessage'] != null && (chatData['lastMessage'] as String).isNotEmpty) {
            isUnread = true;
         }
      } else if (lastMessageTimestamp.compareTo(myLastReadTimestamp) > 0) {
        isUnread = true;
      }
    }

    final isGroup = (groupName != null && groupName.isNotEmpty) || (chatData['participants'] as List).length > 2;

    return ListTile(
      leading: GestureDetector(
        onTap: isGroup ? null : _navigateToProfile,
        child: CircleAvatar(
          child: Icon(isGroup ? Icons.groups : Icons.person),
        ),
      ),
      title: Text(_displayTitle, style: TextStyle(fontWeight: isUnread ? FontWeight.bold : FontWeight.normal)),
      subtitle: Text(
        chatData['lastMessage'] ?? '...',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: isUnread ? FontWeight.bold : FontWeight.normal, color: isUnread ? Theme.of(context).textTheme.bodyLarge?.color : Colors.grey),
      ),
      trailing: isUnread ? CircleAvatar(radius: 6, backgroundColor: Theme.of(context).colorScheme.primary) : null,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ChatScreen(chatId: widget.chatDoc.id, receiverName: _displayTitle),
          ),
        );
      },
    );
  }
}
