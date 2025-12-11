// lib/screens/friends_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:zalo_app/screens/chat_screen.dart';
import 'package:zalo_app/screens/profile_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser!;
  final _searchController = TextEditingController();
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() => _searchText = _searchController.text.toLowerCase()));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // --- CÁC HÀM LOGIC ĐƯỢC PHỤC HỒI ĐẦY ĐỦ ---
  Future<void> _startChat(String receiverId, String receiverName) async {
    final navigator = Navigator.of(context);
    List<String> ids = [_currentUser.uid, receiverId];
    ids.sort();
    String chatId = ids.join('_');
    
    // CHỈ CHUYỂN HƯỚNG, KHÔNG TẠO DOC RỖNG
    navigator.push(MaterialPageRoute(
      builder: (context) => ChatScreen(
        chatId: chatId, 
        receiverName: receiverName,
        initialParticipants: ids, // Truyền tham số để tạo khi gửi tin
      )
    ));
  }

  Future<void> _sendFriendRequest(String receiverId) async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    // Kiểm tra xem có lời mời nào đã tồn tại chưa
    final existingRequest1 = await FirebaseFirestore.instance.collection('notifications').where('senderId', isEqualTo: _currentUser.uid).where('receiverId', isEqualTo: receiverId).where('type', isEqualTo: 'friend_request').get();
    final existingRequest2 = await FirebaseFirestore.instance.collection('notifications').where('senderId', isEqualTo: receiverId).where('receiverId', isEqualTo: _currentUser.uid).where('type', isEqualTo: 'friend_request').get();

    if (existingRequest1.docs.isNotEmpty || existingRequest2.docs.isNotEmpty) {
      scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Bạn đã gửi lời mời hoặc đã nhận được lời mời từ người này.')));
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'type': 'friend_request',
        'senderId': _currentUser.uid,
        'receiverId': receiverId,
        'status': 'pending',
        'timestamp': Timestamp.now(),
        'isRead': false,
      });
      scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Đã gửi lời mời kết bạn!')));
    } catch (e) {
      scaffoldMessenger.showSnackBar(SnackBar(content: Text('Gửi lời mời thất bại: $e')));
    }
  }

  Future<void> _unfriendUser(String friendId, String friendName) async {
    final bool? confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận'),
        content: Text('Bạn có chắc chắn muốn hủy kết bạn với $friendName không?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Không')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Có', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed ?? false) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).update({'friends': FieldValue.arrayRemove([friendId])});
        await FirebaseFirestore.instance.collection('users').doc(friendId).update({'friends': FieldValue.arrayRemove([_currentUser.uid])});
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã hủy kết bạn với $friendName.')));
      } catch (e) {
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Có lỗi xảy ra: $e')));
      }
    }
  }

  // --- WIDGET TÌM KIẾM ĐÃ NÂNG CẤP ---
  Widget _buildSearchResults(List<dynamic> friendIds, List<dynamic> sentRequestIds, List<dynamic> receivedRequestIds) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').where('email', isGreaterThanOrEqualTo: _searchText).where('email', isLessThanOrEqualTo: '$_searchText\uf8ff').limit(10).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.docs.isEmpty) return const Center(child: Text('Không tìm thấy người dùng.'));
        
        return ListView(padding: const EdgeInsets.all(8), children: snapshot.data!.docs.map((doc) {
          if (doc.id == _currentUser.uid) return const SizedBox.shrink();
          final userData = doc.data() as Map<String, dynamic>;
          final targetUserId = doc.id;

          Widget trailingButton;
          if (friendIds.contains(targetUserId)) {
            trailingButton = TextButton(onPressed: () => _startChat(targetUserId, userData['displayName'] ?? userData['email']), child: const Text('Nhắn tin'));
          } else if (sentRequestIds.contains(targetUserId) || receivedRequestIds.contains(targetUserId)) {
            trailingButton = const Chip(label: Text('Chờ xác nhận'));
          } else {
            trailingButton = IconButton(icon: const Icon(Icons.person_add_alt_1_outlined), onPressed: () => _sendFriendRequest(targetUserId));
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 8.0),
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(userData['displayName'] ?? userData['email']),
              subtitle: Text(userData['email']),
              trailing: trailingButton,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (context) => ProfileScreen(userId: targetUserId))),
            ),
          );
        }).toList());
      },
    );
  }

  // --- WIDGET DANH SÁCH BẠN BÈ ---
  Widget _buildFriendList(List<dynamic> friendIds) {
     if (friendIds.isEmpty) return const Center(child: Text('Thêm bạn bè để bắt đầu trò chuyện.'));
     return StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').where(FieldPath.documentId, whereIn: friendIds).snapshots(),
        builder: (context, friendDetailsSnapshot) {
          if (!friendDetailsSnapshot.hasData) return const Center(child: CircularProgressIndicator());
          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: friendDetailsSnapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final friendDoc = friendDetailsSnapshot.data!.docs[index];
              final friendData = friendDoc.data() as Map<String, dynamic>;
              final friendName = friendData['displayName'] ?? friendData['email'] ?? 'Người bạn';
              return Card(
                margin: const EdgeInsets.only(bottom: 8.0),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(friendName),
                  trailing: IconButton(icon: const Icon(Icons.person_remove_outlined, color: Colors.redAccent), onPressed: () => _unfriendUser(friendDoc.id, friendName)),
                  onTap: () => _startChat(friendDoc.id, friendName),
                ),
              );
            },
          );
        },
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bạn bè')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TextField(controller: _searchController, decoration: InputDecoration(hintText: 'Tìm kiếm người dùng bằng email...', prefixIcon: const Icon(Icons.search), suffixIcon: _searchText.isNotEmpty ? IconButton(icon: const Icon(Icons.clear), onPressed: () => _searchController.clear()) : null)),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('notifications').where('type', isEqualTo: 'friend_request').snapshots(),
              builder: (context, notificationSnapshot) {
                 return StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).snapshots(),
                  builder: (context, userSnapshot) {
                      if (!userSnapshot.hasData || !notificationSnapshot.hasData) return const Center(child: CircularProgressIndicator());

                      final List<dynamic> friendIds = (userSnapshot.data!.data() as Map<String, dynamic>)['friends'] ?? [];
                      final sentRequestIds = notificationSnapshot.data!.docs.where((doc) => doc['senderId'] == _currentUser.uid && doc['status'] == 'pending').map((doc) => doc['receiverId']).toList();
                      final receivedRequestIds = notificationSnapshot.data!.docs.where((doc) => doc['receiverId'] == _currentUser.uid && doc['status'] == 'pending').map((doc) => doc['senderId']).toList();

                      return _searchText.isEmpty ? _buildFriendList(friendIds) : _buildSearchResults(friendIds, sentRequestIds, receivedRequestIds);
                  }
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
